# frozen_string_literal: true

# Furstodon: runs every 10 minutes, WHATEVER the stories switch says, so
# turning stories off never leaves media behind.
#
#   1. drops the views of expired or deleted stories at once, even while
#      the story itself is retained for moderation
#   2. drops list entries, tags and views that point at accounts that no
#      longer exist (there are no foreign keys to accounts)
#   3. purges expired or deleted stories that are no longer retained, through
#      Furstodon::StoryPurgeService. Each story is locked with SKIP LOCKED,
#      so two runs never handle the same story
class Furstodon::StoriesCleanupWorker
  include Sidekiq::Worker

  BATCH_SIZE = 500

  sidekiq_options retry: 0, lock: :until_executed, lock_ttl: 1.hour.to_i

  def perform
    delete_stale_views!
    delete_orphaned_rows!
    purge_stories!
  end

  private

  def gone_stories
    Story.where('stories.expires_at <= NOW() OR stories.deleted_at IS NOT NULL')
  end

  def delete_stale_views!
    StoryView.where(story_id: gone_stories.select(:id)).in_batches(of: BATCH_SIZE).delete_all
  end

  def delete_orphaned_rows!
    missing = ->(column) { "NOT EXISTS (SELECT 1 FROM accounts WHERE accounts.id = #{column})" }

    StoryAudienceEntry.where(missing.call('story_audience_entries.account_id')).or(StoryAudienceEntry.where(missing.call('story_audience_entries.target_account_id'))).in_batches(of: BATCH_SIZE).delete_all
    StoryTag.where(missing.call('story_tags.account_id')).in_batches(of: BATCH_SIZE).delete_all
    StoryView.where(missing.call('story_views.account_id')).in_batches(of: BATCH_SIZE).delete_all
    Story.undeleted.where(missing.call('stories.account_id')).in_batches(of: BATCH_SIZE).update_all(deleted_at: Time.now.utc)
  end

  def purge_stories!
    purgeable_ids.each do |id|
      Story.transaction do
        story = Story.lock('FOR UPDATE SKIP LOCKED').find_by(id: id)
        Furstodon::StoryPurgeService.new.call(story) if story
      end
    rescue => e
      Rails.logger.warn("Could not purge story #{id}, retrying on the next run: #{e.class}")
    end
  end

  def purgeable_ids
    gone_stories
      .where('stories.retained_until IS NULL OR stories.retained_until <= NOW()')
      .where('stories.legal_hold_until IS NULL OR stories.legal_hold_until <= NOW()')
      .order(:id)
      .limit(BATCH_SIZE)
      .pluck(:id)
  end
end
