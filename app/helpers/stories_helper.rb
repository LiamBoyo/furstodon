# frozen_string_literal: true

# Furstodon: stories in the moderation and account standing pages.
module StoriesHelper
  # Whether a strike was issued over a story. The link to the story goes when
  # the story is purged; the note left on the report then still tells.
  def story_strike?(strike)
    return false if strike.report.nil?

    strike.report.story_reports.exists? || strike.report.notes.exists?(['content LIKE ?', '[story #%'])
  end

  # An appeal was approved but the stories ban is still on: only an admin can
  # lift it, so they need to be told
  def approved_appeal_during_story_ban?(account)
    banned_at = account.stories_banned_at
    return false if banned_at.nil?

    account.strikes.where(action: :none).joins(:appeal).merge(Appeal.approved).where(appeals: { approved_at: banned_at.. }).any? do |strike|
      story_strike?(strike) || strike.created_at.between?(banned_at - 1.minute, banned_at + 1.minute)
    end
  end

  def story_state(story)
    return 'deleted' if story.deleted_at.present?
    return 'frozen' if story.frozen_for_review?

    story.expired? ? 'expired' : 'live'
  end
end
