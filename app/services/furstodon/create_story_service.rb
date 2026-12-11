# frozen_string_literal: true

# Furstodon: posts a story. The rate limit is counted BEFORE the image is
# processed and given back when anything fails, so parallel uploads cannot
# slip past it. The story and its tags are saved in one transaction: one
# tag that is not allowed rejects the whole story, without saying which.
#
# Callers check StoriesFeature.usable_by? themselves.
module Furstodon
  class CreateStoryService < BaseService
    PERMITTED_ATTRIBUTES = %i(
      kind visibility caption description image
      overlay_text overlay_text_color overlay_position
      background_color_from background_color_to background_angle
    ).freeze

    attr_reader :rate_limiter

    # @param account [Account]
    # @param attributes [Hash] see PERMITTED_ATTRIBUTES
    # @param tag_account_ids [Array<String, Integer>]
    # @return [Story]
    def call(account, attributes, tag_account_ids: [])
      raise Mastodon::NotPermittedError if account.stories_banned_at.present? || !account.local?

      tag_ids = Array(tag_account_ids).map(&:to_s).compact_blank.uniq
      raise_tag_error(account) if tag_ids.size > Story::MAX_TAGS

      @rate_limiter = Furstodon::StoriesRateLimiter.new(account, family: :stories)
      @rate_limiter.record!

      begin
        create_story(account, attributes.to_h.symbolize_keys.slice(*PERMITTED_ATTRIBUTES), tag_ids)
      rescue
        @rate_limiter.rollback!
        raise
      end
    end

    private

    def create_story(account, attributes, tag_ids)
      story = nil

      Story.transaction do
        story = Story.create!(attributes.merge(account: account))
        tag_accounts(tag_ids).each { |tagged| StoryTag.create!(story: story, account: tagged) }
        story
      end
    rescue => e
      # Paperclip writes the file inside the transaction (after_save): a
      # rollback would leave it behind
      remove_written_file(story)
      raise e unless e.is_a?(ActiveRecord::RecordInvalid) && e.record.is_a?(StoryTag)

      raise_tag_error(account)
    end

    def remove_written_file(story)
      return if story.nil? || story.image.blank?

      story.image.clear
      story.image.flush_deletes
    rescue => e
      Rails.logger.warn("Could not remove the image of a story that failed to save: #{e.class}")
    end

    def tag_accounts(tag_ids)
      accounts = Account.local.where(id: tag_ids).to_a
      raise(ActiveRecord::RecordInvalid, StoryTag.new.tap { |tag| tag.errors.add(:account, :invalid) }) if accounts.size != tag_ids.size

      accounts
    end

    # Never reveals which tagged account was refused or why
    def raise_tag_error(account)
      story = Story.new(account: account)
      story.errors.add(:tags, :invalid)
      raise ActiveRecord::RecordInvalid, story
    end
  end
end
