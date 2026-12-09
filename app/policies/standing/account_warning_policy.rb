# frozen_string_literal: true

# Furstodon: who may change a strike's standing (see StandingFeature). Only
# admins, meaning roles that can manage server settings, the same check as
# LocalEventsFeature.admin?. Used as authorize([:standing, strike], ...).
# Moderators (manage_users, manage_reports, manage_appeals) issue strikes
# with an expiry and read the standing, but cannot change it afterwards.
# Nothing here lifts a limit or suspension.
class Standing::AccountWarningPolicy < ApplicationPolicy
  # Change the expiry or expire it now. Pointless once the strike no longer
  # counts for another reason.
  def update_expiry?
    admin? && !record.revoked? && !record.overruled?
  end

  def revoke?
    admin? && !record.revoked?
  end

  private

  def admin?
    StandingFeature.enabled? && role.can?(:manage_settings)
  end
end
