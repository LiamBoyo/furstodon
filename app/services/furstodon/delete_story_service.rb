# frozen_string_literal: true

# Furstodon: the author deletes their own story. It disappears for everyone
# at once. Unreported stories are purged right away (media first); reported
# ones stay hidden, for moderators only, until their retention ends and the
# cleanup worker purges them.
module Furstodon
  class DeleteStoryService < BaseService
    # @param account [Account] must be the author
    # @param story [Story]
    def call(account, story)
      raise Mastodon::NotPermittedError unless story.account_id == account.id

      story.update!(deleted_at: Time.now.utc) if story.deleted_at.nil?
      Furstodon::StoryPurgeService.new.call(story)
    rescue Mastodon::NotPermittedError
      raise
    rescue => e
      # Hidden already; the cleanup worker retries the purge
      Rails.logger.warn("Could not purge deleted story #{story.id} yet: #{e.class}")
      false
    end
  end
end
