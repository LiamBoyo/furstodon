# frozen_string_literal: true

# Furstodon: moderator actions on stories. Every action is written to the
# audit log and closes the story's open reports.
#
#   dismiss!       unfreeze; later reports count again from now on; retention
#                  ends (manage_reports)
#   delete!        hide for good; media stays for the retention period, then
#                  goes; optional strike (manage_reports, reason required)
#   warn!          strike only (manage_reports, reason required)
#   ban!           the account may not post stories, its stories are deleted
#                  and it gets a strike (manage_reports, reason required)
#   unban!         lifts a stories ban (manage_settings only)
#   legal_hold!    keeps the media up to LEGAL_HOLD_MAX_DAYS under the hold
#                  prefix, outside the bucket lifecycle (manage_settings only)
#
# Strikes are regular AccountWarnings (action "none") whose text is the
# reason, so the author sees it, can appeal it, and it counts towards the
# account standing. The reason must say why, at least REASON_MIN_LENGTH
# characters; for illegal content the category and reason only, never
# details of the content.
module Furstodon
  class StoryModerationService
    include AccountableConcern

    REASON_MIN_LENGTH = 20
    LEGAL_HOLD_MAX_DAYS = 90

    class ReasonMissingError < StandardError; end

    attr_reader :current_account

    # @param current_account [Account] the moderator
    def initialize(current_account)
      @current_account = current_account
    end

    def dismiss!(story)
      require_permission!(:manage_reports)

      story.update!(frozen_at: nil, reviewed_at: Time.now.utc, retained_until: nil)
      log_action(:unfreeze_story, story)
      resolve_reports!(story)
    end

    def delete!(story, reason:, strike: true)
      require_permission!(:manage_reports)
      require_reason!(reason)

      Story.transaction do
        story.update!(deleted_at: Time.now.utc) if story.deleted_at.nil?
        log_action(:destroy_story, story)
        strike!(story.account, story, reason) if strike
        resolve_reports!(story)
      end
    end

    def warn!(story, reason:)
      require_permission!(:manage_reports)
      require_reason!(reason)

      Story.transaction do
        strike!(story.account, story, reason)
        resolve_reports!(story)
      end
    end

    # @param account [Account]
    # @param story [Story, nil] the story that led to the ban, if any
    def ban!(account, reason:, story: nil)
      require_permission!(:manage_reports)
      require_reason!(reason)

      Story.transaction do
        account.update!(stories_banned_at: Time.now.utc)
        Story.where(account_id: account.id, deleted_at: nil).update_all(deleted_at: Time.now.utc)
        log_action(:ban_stories, account)
        strike!(account, story, reason)
        resolve_reports!(story) if story
      end
    end

    def unban!(account)
      require_permission!(:manage_settings)

      account.update!(stories_banned_at: nil)
      log_action(:unban_stories, account)
    end

    def legal_hold!(story, reason:, days: LEGAL_HOLD_MAX_DAYS)
      require_permission!(:manage_settings)
      require_reason!(reason)

      days = days.to_i.clamp(1, LEGAL_HOLD_MAX_DAYS)
      StoriesStorage.hold_media!(story.image_storage_token) if story.image_storage_token.present?
      story.update!(legal_hold_until: Time.now.utc + days.days)
      log_action(:legal_hold_story, story, recorded_changes: { 'days' => days, 'reason' => reason.strip }, recorded_changes_format: 'furstodon_story_legal_hold_1.0')
    end

    private

    def require_permission!(permission)
      raise Mastodon::NotPermittedError unless current_account&.user&.role&.can?(permission)
    end

    def require_reason!(reason)
      raise ReasonMissingError if reason.to_s.strip.length < REASON_MIN_LENGTH
    end

    def strike!(account, story, reason)
      report = story && Report.joins(:story_reports).where(story_reports: { story_id: story.id }).order(id: :desc).first

      warning = account.strikes.create!(
        account: current_account,
        report: report,
        action: :none,
        text: reason.strip,
        expires_at: StandingFeature.expires_at_for(nil)
      )
      log_action(:create, warning)

      return unless account.local? && account.user.present?

      UserMailer.warning(account.user, warning).deliver_later!
      LocalNotificationWorker.perform_async(account.id, warning.id, 'AccountWarning', 'moderation_warning')
    end

    def resolve_reports!(story)
      Report.unresolved.joins(:story_reports).where(story_reports: { story_id: story.id }).find_each do |report|
        log_action(:resolve, report)
        report.resolve!(current_account)
      end
    end
  end
end
