# frozen_string_literal: true

# Furstodon: reports a story. Uses the regular Report model (so moderators
# get the usual report flow: assignment, notes, strikes, action log), linked
# through story_reports. Unlike ReportService nothing is ever forwarded:
# stories do not federate.
#
# Reporting keeps the story's media for RETENTION after the report, even
# past its expiry, so moderators can still review it. "legal" reports are
# always brought to the moderators' attention, even when the author already
# has open reports. Then StoryFreezeService decides whether to freeze.
module Furstodon
  class ReportStoryService < BaseService
    RETENTION = 7.days
    COMMENT_LIMIT = 1_000

    # @param source_account [Account]
    # @param story [Story]
    # @param category [String]
    # @param comment [String]
    # @param rule_ids [Array<Integer>]
    # @return [Report]
    def call(source_account, story, category: 'other', comment: '', rule_ids: nil)
      raise ActiveRecord::RecordNotFound unless story.visible_to?(source_account)

      existing = existing_report(source_account, story)
      return existing if existing

      limiter = Furstodon::StoriesRateLimiter.new(source_account, family: :story_reports)
      limiter.record!

      begin
        report = create_report!(source_account, story, category, comment.to_s.strip.first(COMMENT_LIMIT), rule_ids)
      rescue
        limiter.rollback!
        raise
      end

      notify_staff!(report, story)
      Furstodon::StoryFreezeService.new.call(story.reload)
      report
    end

    private

    def existing_report(source_account, story)
      Report.joins(:story_reports).find_by(account_id: source_account.id, story_reports: { story_id: story.id })
    end

    def create_report!(source_account, story, category, comment, rule_ids)
      Report.transaction do
        report = source_account.reports.create!(
          target_account: story.account,
          status_ids: [],
          comment: comment,
          category: category,
          rule_ids: rule_ids,
          forwarded: false
        )
        StoryReport.create!(report: report, story: story)

        story.with_lock do
          retain_until = report.created_at + RETENTION
          story.update!(retained_until: retain_until) if story.retained_until.nil? || story.retained_until < retain_until
        end

        report
      end
    end

    def notify_staff!(report, story)
      return if !report.legal? && report.unresolved_siblings?

      User.those_who_can(:manage_reports).includes(:account).find_each do |user|
        LocalNotificationWorker.perform_async(user.account_id, report.id, 'Report', 'admin.report')
        next unless user.allows_report_emails?

        if report.legal?
          StoriesAdminMailer.with(recipient: user.account).urgent_report(report, story).deliver_later
        else
          AdminMailer.with(recipient: user.account).new_report(report).deliver_later
        end
      end
    end
  end
end
