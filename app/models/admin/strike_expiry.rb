# frozen_string_literal: true

# Furstodon: lets a moderator pick how long a strike counts towards the
# account standing (see StandingFeature). Blank means the configured default,
# 'never' means no expiry. The choice and the resulting time are written to
# the audit log. Nothing changes when FURSTODON_STANDING_ENABLED is false.
# Prepended to Admin::BaseAction so the log entry follows every strike.
module Admin::StrikeExpiry
  extend ActiveSupport::Concern

  LOG_FORMAT = 'furstodon_strike_expiry_1.0'

  prepended do
    attribute :expires_in_days, :string

    validate :validate_expires_in_days, if: -> { StandingFeature.enabled? }
  end

  private

  def process_strike!(...)
    super.tap { log_strike_expiry! }
  end

  def standing_expires_at
    @standing_expires_at ||= StandingFeature.expires_at_for(expires_in_days)
  end

  def log_strike_expiry!
    return unless StandingFeature.enabled? && warning.present?

    log_action(
      :set_expiry,
      warning,
      recorded_changes: {
        'choice' => expires_in_days.presence || 'default',
        'expires_at' => warning.expires_at&.iso8601,
      },
      recorded_changes_format: LOG_FORMAT
    )
  end

  def validate_expires_in_days
    errors.add(:expires_in_days, :invalid) unless StandingFeature.valid_expiry_choice?(expires_in_days)
  end
end
