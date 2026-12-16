# frozen_string_literal: true

# Furstodon: freezes a story (hidden from everyone but its author, who sees
# it as under review) once enough DIFFERENT eligible accounts have reported
# it since the last time a moderator reviewed it.
#
# Against brigading only established accounts count: old enough, confirmed,
# approved, with some posts, and not limited themselves. Reports from other
# accounts are kept and shown to moderators, but never freeze a story.
#
#   FURSTODON_STORIES_FREEZE_THRESHOLD      distinct reporters (default 3)
#   FURSTODON_STORIES_REPORTER_MIN_DAYS     account age in days (default 7)
#   FURSTODON_STORIES_REPORTER_MIN_STATUSES posts (default 5)
module Furstodon
  class StoryFreezeService < BaseService
    DEFAULT_THRESHOLD = 3
    DEFAULT_MIN_DAYS = 7
    DEFAULT_MIN_STATUSES = 5

    def self.threshold
      env_value('FURSTODON_STORIES_FREEZE_THRESHOLD', DEFAULT_THRESHOLD)
    end

    def self.min_days
      env_value('FURSTODON_STORIES_REPORTER_MIN_DAYS', DEFAULT_MIN_DAYS)
    end

    def self.min_statuses
      env_value('FURSTODON_STORIES_REPORTER_MIN_STATUSES', DEFAULT_MIN_STATUSES)
    end

    def self.env_value(name, default)
      value = Integer(ENV.fetch(name, ''), exception: false)
      value.present? && value.positive? ? value : default
    end

    # Accounts whose reports count towards freezing
    def self.eligible_reporters
      Account.local
        .joins(:user, :account_stat)
        .where(suspended_at: nil, silenced_at: nil, sensitized_at: nil, stories_banned_at: nil)
        .where(accounts: { created_at: ..min_days.days.ago })
        .where(users: { approved: true, disabled: false })
        .where.not(users: { confirmed_at: nil })
        .where(account_stats: { statuses_count: min_statuses.. })
    end

    # @param story [Story]
    # @return [Integer] distinct eligible reporters since the last review
    def self.eligible_reporter_count(story)
      reports = Report.joins(:story_reports).where(story_reports: { story_id: story.id }).where.not(account_id: story.account_id)
      reports = reports.where(reports: { created_at: story.reviewed_at.. }) if story.reviewed_at.present?

      reports.where(account_id: eligible_reporters.select(:id)).distinct.count(:account_id)
    end

    # @param story [Story]
    # @return [Boolean] whether the story was frozen now
    def call(story)
      frozen = story.with_lock do
        next false if story.frozen_at.present? || story.deleted_at.present?
        next false if self.class.eligible_reporter_count(story) < self.class.threshold

        story.update!(frozen_at: Time.now.utc)
        Admin::ActionLog.create!(account: Account.representative, action: :freeze, target: story)
        true
      end

      notify_staff!(story) if frozen
      frozen
    end

    private

    def notify_staff!(story)
      User.those_who_can(:manage_reports).includes(:account).find_each do |user|
        StoriesAdminMailer.with(recipient: user.account).story_frozen(story).deliver_later if user.allows_report_emails?
      end
    end
  end
end
