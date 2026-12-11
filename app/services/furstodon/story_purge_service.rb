# frozen_string_literal: true

# Furstodon: the one path that removes a story for good. Expiry, the
# author's delete, moderator deletes and account deletion all end here,
# through Furstodon::StoriesCleanupWorker.
#
# Order, so the non-cascading story_reports foreign key never blocks:
#
#   1. delete the media (live and held copies). On failure stop here; the
#      story stays hidden (expired or deleted) and the next run retries
#   2. for reported stories, add one metadata-only ReportNote to each report
#      (never the content), so the report history stays readable
#   3. in one transaction: delete the story_reports rows (the reports stay),
#      then the story; its views and tags go by cascade
#
# Stories still under retention or legal hold are left alone.
module Furstodon
  class StoryPurgeService < BaseService
    # @param story [Story]
    # @return [Boolean] whether the story was purged
    def call(story)
      return false if story.retained?

      StoriesStorage.delete_media!(story.image_storage_token)
      add_report_notes(story)

      Story.transaction do
        StoryReport.where(story_id: story.id).delete_all
        Story.where(id: story.id).delete_all
      end

      true
    end

    private

    def add_report_notes(story)
      marker = "[story ##{story.id}]"

      Report.joins(:story_reports).where(story_reports: { story_id: story.id }).find_each do |report|
        next if report.notes.exists?(['content LIKE ?', "#{ReportNote.sanitize_sql_like(marker)}%"])

        report.notes.create!(account: Account.representative, content: note_content(story, marker))
      end
    end

    def note_content(story, marker)
      values = {
        marker: marker,
        kind: story.kind,
        visibility: story.visibility,
        created_at: story.created_at.utc.iso8601,
        expires_at: story.expires_at.utc.iso8601,
        reporters: story.story_reports.count,
        purged_at: Time.now.utc.iso8601,
      }

      default = "#{values[:marker]} Story removed. Kind: #{values[:kind]}, visibility: #{values[:visibility]}, " \
                "posted: #{values[:created_at]}, expired: #{values[:expires_at]}, reports: #{values[:reporters]}. " \
                "Media deleted at #{values[:purged_at]}."

      I18n.t('furstodon.stories.report_note', **values, default: default)
    end
  end
end
