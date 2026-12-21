# frozen_string_literal: true

# Furstodon: an admin can revoke a strike for the account standing. The strike
# is kept, with who revoked it, when and why. This is not an approved appeal
# (overruled_at): appeals, their emails and upstream counts stay untouched.
# Revoking never lifts a limit or suspension that is in force.
module AccountWarning::Revocation
  extend ActiveSupport::Concern

  REASON_LENGTH_LIMIT = 500

  included do
    belongs_to :revoked_by_account, class_name: 'Account', optional: true

    validates :revocation_reason, presence: true, length: { maximum: REASON_LENGTH_LIMIT }, if: :revoked?
  end

  def revoked?
    revoked_at.present?
  end

  # @param by [Account] the admin
  # @param reason [String]
  def revoke!(by:, reason:)
    update!(revoked_at: Time.now.utc, revoked_by_account: by, revocation_reason: reason.to_s.strip)
  end
end
