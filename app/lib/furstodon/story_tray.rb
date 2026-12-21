# frozen_string_literal: true

# Furstodon: the stories tray of one viewer, in two separate sections whose
# order is fixed and cannot be changed by any parameter:
#
#   following  followed authors only. Authors with an unseen story first,
#              then the fully seen ones; each part by the author's latest
#              story, newest first. At most MAX_FOLLOWING_AUTHORS authors.
#   discover   public stories of verified, unfollowed authors, at most
#              DISCOVER_LIMIT stories, newest first, grouped by author.
#              Empty when the viewer turned discovery off.
#
# A story never appears in both. Within an author, stories run oldest
# first. All filtering happens in SQL through Story::Visibility.
module Furstodon
  class StoryTray
    MAX_FOLLOWING_AUTHORS = 100
    DISCOVER_LIMIT = 20

    DISCOVER_SQL = <<~SQL.squish.freeze
      accounts.discoverable IS DISTINCT FROM FALSE
      AND #{Story::Visibility::AUTHOR_AVAILABLE_SQL}
      AND #{Story::Visibility::VERIFIED_AUTHOR_SQL}
      AND #{Story::Visibility::NOT_HIDDEN_SQL}
      AND #{Story::Visibility::NO_BLOCK_OR_MUTE_SQL}
      AND NOT #{Story::Visibility::FOLLOWS_AUTHOR_SQL}
    SQL

    Group = Struct.new(:account, :stories, :unseen_count, :tagged, keyword_init: true) do
      def seen?
        unseen_count.zero?
      end

      def latest_id
        stories.last.id
      end
    end

    # @param viewer [Account]
    # @param show_discovery [Boolean]
    def initialize(viewer, show_discovery: true)
      @viewer = viewer
      @show_discovery = show_discovery
    end

    # @return [Array<Group>]
    def following
      @following ||= begin
        groups = group(following_scope.to_a)
        unseen, seen = groups.partition { |group| !group.seen? }

        (by_latest(unseen) + by_latest(seen)).first(MAX_FOLLOWING_AUTHORS)
      end
    end

    # @return [Array<Group>]
    def discover
      @discover ||= @show_discovery ? by_latest(group(discover_scope.to_a)) : []
    end

    private

    def following_scope
      with_viewer_flags(Story.visible_to(@viewer).where(Story::Visibility::FOLLOWS_AUTHOR_SQL, viewer_id: @viewer.id))
    end

    def discover_scope
      scope = Story.live.joins(:account)
        .where(visibility: :public)
        .where.not(account_id: @viewer.id)
        .where(accounts: { locked: false, silenced_at: nil })
        .where(DISCOVER_SQL, viewer_id: @viewer.id)
        .reorder(id: :desc)
        .limit(DISCOVER_LIMIT)

      with_viewer_flags(scope)
    end

    def with_viewer_flags(scope)
      scope.includes(:account).select(
        'stories.*',
        Story.sanitize_sql_array(['EXISTS (SELECT 1 FROM story_views WHERE story_views.story_id = stories.id AND story_views.account_id = ?) AS seen_by_viewer', @viewer.id]),
        Story.sanitize_sql_array(['EXISTS (SELECT 1 FROM story_tags WHERE story_tags.story_id = stories.id AND story_tags.account_id = ?) AS viewer_tagged', @viewer.id])
      )
    end

    def group(stories)
      stories.group_by(&:account_id).map do |_account_id, author_stories|
        author_stories = author_stories.sort_by(&:id)

        Group.new(
          account: author_stories.first.account,
          stories: author_stories,
          unseen_count: author_stories.count { |story| !story.seen_by_viewer },
          tagged: author_stories.any?(&:viewer_tagged)
        )
      end
    end

    def by_latest(groups)
      groups.sort_by { |group| -group.latest_id }
    end
  end
end
