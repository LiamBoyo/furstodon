# frozen_string_literal: true

# Furstodon: the standing of a local account, worked out from its active
# (not overruled, not revoked, not expired) strikes. Shown only to the account
# owner and to staff; it never federates and is not part of any API.
#
#   points = sum of StandingFeature.weights[action] over active strikes
#
#   suspended  the account is suspended or its login is disabled
#   at_risk    points >= thresholds[2]
#   limited    points >= thresholds[1], or the account is limited (silenced)
#   warned     points >= thresholds[0]
#   good       otherwise
#
# The level only describes the account: an expired strike never lifts a
# limit or suspension that is still in force.
class AccountStanding
  attr_reader :account

  # @param account [Account]
  def initialize(account)
    @account = account
  end

  # @return [Array<AccountWarning>] newest first
  def strikes
    @strikes ||= account.strikes.includes(:appeal, :report, :account, :revoked_by_account).latest.to_a
  end

  def active_strikes
    @active_strikes ||= strikes.select(&:standing_active?)
  end

  def inactive_strikes
    @inactive_strikes ||= strikes.reject(&:standing_active?)
  end

  def points
    @points ||= begin
      weights = StandingFeature.weights
      active_strikes.sum { |strike| weights.fetch(strike.action, 0) }
    end
  end

  # @return [String] one of StandingFeature::LEVELS
  def level
    @level ||= if account.suspended? || account.user&.disabled?
                 'suspended'
               else
                 by_points = level_for_points
                 account.silenced? ? worst_of(by_points, 'limited') : by_points
               end
  end

  def level_index
    StandingFeature::LEVELS.index(level)
  end

  private

  def level_for_points
    warned, limited, at_risk = StandingFeature.thresholds

    if points >= at_risk
      'at_risk'
    elsif points >= limited
      'limited'
    elsif points >= warned
      'warned'
    else
      'good'
    end
  end

  def worst_of(*levels)
    levels.max_by { |level| StandingFeature::LEVELS.index(level) }
  end
end
