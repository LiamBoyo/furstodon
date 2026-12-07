# frozen_string_literal: true

# Furstodon: who may see and act on a local event.
#
# A private event is visible to its organizer and invited accounts only;
# controllers answer 404 (not 403) whenever show? fails, so the existence of
# a private event is never revealed.
class LocalEventPolicy < ApplicationPolicy
  def index?
    user_signed_in?
  end

  def show?
    return false if organizer.unavailable?
    return true if organizer?
    return false if current_account.present? && organizer.blocking_or_domain_blocking?(current_account)

    if record.public_visibility?
      !record.hidden? || moderator?
    else
      !record.hidden? && record.invited?(current_account)
    end
  end

  def create?
    user_signed_in? &&
      current_account.local? &&
      !current_account.suspended? &&
      !current_account.silenced? &&
      !LocalEventCreationBlock.exists?(account_id: current_account.id)
  end

  def update?
    organizer?
  end

  def destroy?
    organizer?
  end

  def participate?
    user_signed_in? && show? && !record.ended?
  end

  def participants?
    show?
  end

  def manage_invitations?
    organizer? && record.private_visibility?
  end

  private

  def organizer?
    current_account.present? && current_account.id == record.account_id
  end

  def organizer
    record.account
  end

  def moderator?
    role.can?(:manage_reports)
  end
end
