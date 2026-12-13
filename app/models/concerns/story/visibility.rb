# frozen_string_literal: true

# Furstodon: the single place that decides who may see a story. Every read
# path (tray, discover, a single story, media, views, tags) goes through
# these scopes; nothing filters stories anywhere else, and the UI never
# filters at all.
#
# A viewer V sees story S by author A (A != V) when all of these hold:
#
#   1. S is live: not deleted, not frozen, not expired
#   2. A is local and not suspended
#   3. V is not on A's hidden list (wins over every visibility)
#   4. neither A nor V blocks the other; V does not mute A
#   5. by visibility:
#        followers      V follows A
#        close friends  V is on A's close friends list AND follows A
#        public         V follows A, or A is verified (badge)
#
# Authors see their own stories while they are neither deleted nor expired,
# frozen ones included (shown as under review).
#
# Each condition is an EXISTS / NOT EXISTS on an indexed table.
module Story::Visibility
  extend ActiveSupport::Concern

  VISIBILITY_FOLLOWERS = 0
  VISIBILITY_CLOSE_FRIENDS = 1
  VISIBILITY_PUBLIC = 2

  LIST_CLOSE_FRIENDS = 0
  LIST_HIDDEN = 1

  # SQL fragments, shared with the tray. Each expects `stories` and
  # `accounts` (the author) in scope and a :viewer_id bind. Constants, so
  # nothing is ever interpolated at query time.

  AUTHOR_AVAILABLE_SQL = 'accounts.suspended_at IS NULL AND accounts.domain IS NULL'

  NOT_HIDDEN_SQL = <<~SQL.squish.freeze
    NOT EXISTS (SELECT 1 FROM story_audience_entries hidden_entries
                WHERE hidden_entries.account_id = stories.account_id
                  AND hidden_entries.target_account_id = :viewer_id
                  AND hidden_entries.list_type = #{LIST_HIDDEN})
  SQL

  NO_BLOCK_OR_MUTE_SQL = <<~SQL.squish.freeze
    NOT EXISTS (SELECT 1 FROM blocks author_blocks
                WHERE author_blocks.account_id = stories.account_id AND author_blocks.target_account_id = :viewer_id)
    AND NOT EXISTS (SELECT 1 FROM blocks viewer_blocks
                    WHERE viewer_blocks.account_id = :viewer_id AND viewer_blocks.target_account_id = stories.account_id)
    AND NOT EXISTS (SELECT 1 FROM mutes viewer_mutes
                    WHERE viewer_mutes.account_id = :viewer_id AND viewer_mutes.target_account_id = stories.account_id
                      AND (viewer_mutes.expires_at IS NULL OR viewer_mutes.expires_at > NOW()))
  SQL

  FOLLOWS_AUTHOR_SQL = <<~SQL.squish.freeze
    EXISTS (SELECT 1 FROM follows viewer_follows
            WHERE viewer_follows.account_id = :viewer_id AND viewer_follows.target_account_id = stories.account_id)
  SQL

  CLOSE_FRIEND_SQL = <<~SQL.squish.freeze
    EXISTS (SELECT 1 FROM story_audience_entries close_entries
            WHERE close_entries.account_id = stories.account_id
              AND close_entries.target_account_id = :viewer_id
              AND close_entries.list_type = #{LIST_CLOSE_FRIENDS})
  SQL

  # badge_level 0 is "unverified" (see Account)
  VERIFIED_AUTHOR_SQL = 'accounts.badge_level <> 0'

  VISIBLE_TO_SQL = <<~SQL.squish.freeze
    stories.account_id <> :viewer_id
    AND #{AUTHOR_AVAILABLE_SQL}
    AND #{NOT_HIDDEN_SQL}
    AND #{NO_BLOCK_OR_MUTE_SQL}
    AND (
      (stories.visibility IN (#{VISIBILITY_FOLLOWERS}, #{VISIBILITY_PUBLIC}) AND #{FOLLOWS_AUTHOR_SQL})
      OR (stories.visibility = #{VISIBILITY_CLOSE_FRIENDS} AND #{CLOSE_FRIEND_SQL} AND #{FOLLOWS_AUTHOR_SQL})
      OR (stories.visibility = #{VISIBILITY_PUBLIC} AND #{VERIFIED_AUTHOR_SQL})
    )
  SQL

  OWN_SQL = 'stories.account_id = :viewer_id AND stories.deleted_at IS NULL AND stories.expires_at > NOW()'

  ACCESSIBLE_SQL = <<~SQL.squish.freeze
    (#{OWN_SQL})
    OR (stories.deleted_at IS NULL AND stories.frozen_at IS NULL AND stories.expires_at > NOW() AND #{VISIBLE_TO_SQL})
  SQL

  class_methods do
    # Other accounts' stories the viewer may see
    # @param viewer [Account, nil]
    def visible_to(viewer)
      return none if viewer.nil?

      live.joins(:account).where(VISIBLE_TO_SQL, viewer_id: viewer.id)
    end

    # visible_to plus the viewer's own undeleted, unexpired stories
    # @param viewer [Account, nil]
    def accessible_by(viewer)
      return none if viewer.nil?

      joins(:account).where(ACCESSIBLE_SQL, viewer_id: viewer.id)
    end
  end

  # @param viewer [Account, nil]
  def visible_to?(viewer)
    self.class.visible_to(viewer).exists?(id)
  end
end
