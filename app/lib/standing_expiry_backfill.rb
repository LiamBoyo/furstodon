# frozen_string_literal: true

# Furstodon: opt-in backfill of expires_at for strikes issued before strike
# expiry existed (see the furstodon:standing:backfill_expiry rake task).
# Strikes with no expiry, not overruled or revoked, and without a logged
# expiry choice get expires_at = created_at + days. Strikes a moderator issued
# with "never expires", or an admin later set to it, have a set_expiry or
# update_expiry log entry and are left alone.
class StandingExpiryBackfill
  Result = Data.define(:total, :expired, :active)

  attr_reader :days, :before

  # @param days [Integer] 1..StandingFeature::MAX_EXPIRY_DAYS
  # @param before [Time, nil] only strikes created before this time
  def initialize(days:, before: nil)
    raise ArgumentError, "days must be between 1 and #{StandingFeature::MAX_EXPIRY_DAYS}" unless days.is_a?(Integer) && days.between?(1, StandingFeature::MAX_EXPIRY_DAYS)

    @days = days
    @before = before
  end

  def scope
    logged = Admin::ActionLog.where(action: %w(set_expiry update_expiry), target_type: 'AccountWarning').select(:target_id)
    strikes = AccountWarning.where(expires_at: nil, overruled_at: nil, revoked_at: nil).where.not(id: logged)
    before ? strikes.where(created_at: ...before) : strikes
  end

  # Counts what a backfill would do, without writing.
  # @return [Result]
  def preview
    cutoff = days.days.ago
    total = scope.count
    expired = scope.where(created_at: ..cutoff).count

    Result.new(total:, expired:, active: total - expired)
  end

  # @return [Result] the counts before the update
  def apply!
    result = preview

    scope.in_batches(of: 1_000) do |batch|
      batch.update_all(["expires_at = created_at + (? * INTERVAL '1 day'), updated_at = ?", days, Time.now.utc])
    end

    result
  end
end
