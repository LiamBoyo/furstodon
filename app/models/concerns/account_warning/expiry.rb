# frozen_string_literal: true

# Furstodon: an optional expiry on strikes, for the account standing page. A
# strike counts towards the standing while it is active: not overruled by an
# approved appeal, not revoked by an admin (AccountWarning::Revocation) and
# not past its expiry. A NULL expires_at never expires.
# The expiry only changes what the standing page shows: it never lifts a
# limit or suspension that is in force.
module AccountWarning::Expiry
  extend ActiveSupport::Concern

  included do
    scope :standing_active, -> { where(overruled_at: nil, revoked_at: nil).where('account_warnings.expires_at IS NULL OR account_warnings.expires_at > ?', Time.now.utc) }
    scope :standing_inactive, -> { where.not(overruled_at: nil).or(where.not(revoked_at: nil)).or(where(expires_at: ..Time.now.utc)) }
  end

  def expired?
    expires_at.present? && expires_at <= Time.now.utc
  end

  def standing_active?
    !overruled? && !revoked? && !expired?
  end
end
