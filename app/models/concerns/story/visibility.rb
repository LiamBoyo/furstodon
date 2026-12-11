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

  class_methods do
    # Other accounts' stories the viewer may see
    # @param viewer [Account, nil]
    def visible_to(viewer)
      return none if viewer.nil?

      live.joins(:account).where(visible_to_sql, viewer_id: viewer.id)
    end

    # visible_to plus the viewer's own undeleted, unexpired stories
    # @param viewer [Account, nil]
    def accessible_by(viewer)
      return none if viewer.nil?

      joins(:account).where("(#{own_sql}) OR (stories.deleted_at IS NULL AND stories.frozen_at IS NULL AND stories.expires_at > NOW() AND #{visible_to_sql})", viewer_id: viewer.id)
    end

    # SQL fragments, shared with the tray and discover queries. Each expects
    # `stories` and `accounts` (the author) in scope and a :viewer_id bind.

    def author_available_sql
      'accounts.suspended_at IS NULL AND accounts.domain IS NULL'
    end

    def not_hidden_sql
      <<~SQL.squish
        NOT EXISTS (SELECT 1 FROM story_audience_entries hidden_entries
                    WHERE hidden_entries.account_id = stories.account_id
                      AND hidden_entries.target_account_id = :viewer_id
                      AND hidden_entries.list_type = #{LIST_HIDDEN})
      SQL
    end

    def no_block_or_mute_sql
      <<~SQL.squish
        NOT EXISTS (SELECT 1 FROM blocks author_blocks
                    WHERE author_blocks.account_id = stories.account_id AND author_blocks.target_account_id = :viewer_id)
        AND NOT EXISTS (SELECT 1 FROM blocks viewer_blocks
                        WHERE viewer_blocks.account_id = :viewer_id AND viewer_blocks.target_account_id = stories.account_id)
        AND NOT EXISTS (SELECT 1 FROM mutes viewer_mutes
                        WHERE viewer_mutes.account_id = :viewer_id AND viewer_mutes.target_account_id = stories.account_id
                          AND (viewer_mutes.expires_at IS NULL OR viewer_mutes.expires_at > NOW()))
      SQL
    end

    def follows_author_sql
      <<~SQL.squish
        EXISTS (SELECT 1 FROM follows viewer_follows
                WHERE viewer_follows.account_id = :viewer_id AND viewer_follows.target_account_id = stories.account_id)
      SQL
    end

    def close_friend_sql
      <<~SQL.squish
        EXISTS (SELECT 1 FROM story_audience_entries close_entries
                WHERE close_entries.account_id = stories.account_id
                  AND close_entries.target_account_id = :viewer_id
                  AND close_entries.list_type = #{LIST_CLOSE_FRIENDS})
      SQL
    end

    def verified_author_sql
      "accounts.badge_level <> #{Account.badge_levels[:unverified]}"
    end

    def visible_to_sql
      <<~SQL.squish
        stories.account_id <> :viewer_id
        AND #{author_available_sql}
        AND #{not_hidden_sql}
        AND #{no_block_or_mute_sql}
        AND (
          (stories.visibility IN (#{VISIBILITY_FOLLOWERS}, #{VISIBILITY_PUBLIC}) AND #{follows_author_sql})
          OR (stories.visibility = #{VISIBILITY_CLOSE_FRIENDS} AND #{close_friend_sql} AND #{follows_author_sql})
          OR (stories.visibility = #{VISIBILITY_PUBLIC} AND #{verified_author_sql})
        )
      SQL
    end

    def own_sql
      'stories.account_id = :viewer_id AND stories.deleted_at IS NULL AND stories.expires_at > NOW()'
    end
  end

  # @param viewer [Account, nil]
  def visible_to?(viewer)
    self.class.visible_to(viewer).exists?(id)
  end
end
