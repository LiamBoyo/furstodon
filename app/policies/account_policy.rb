# frozen_string_literal: true

class AccountPolicy < ApplicationPolicy
  def index?
    role.can?(:manage_users)
  end

  def show?
    role.can?(:manage_users)
  end

  def warn?
    role.can?(:manage_users, :manage_reports) && role.overrides?(record.user_role)
  end

  def suspend?
    role.can?(:manage_users, :manage_reports) && role.overrides?(record.user_role) && !record.instance_actor?
  end

  def destroy?
    record.suspended_temporarily? && role.can?(:delete_user_data)
  end

  def unsuspend?
    role.can?(:manage_users) && record.suspension_origin_local?
  end

  def sensitive?
    role.can?(:manage_users, :manage_reports) && role.overrides?(record.user_role)
  end

  def unsensitive?
    role.can?(:manage_users)
  end

  def silence?
    role.can?(:manage_users, :manage_reports) && role.overrides?(record.user_role)
  end

  def unsilence?
    role.can?(:manage_users)
  end

  def redownload?
    role.can?(:manage_federation)
  end

  def remove_avatar?
    role.can?(:manage_users, :manage_reports) && role.overrides?(record.user_role)
  end

  def remove_header?
    role.can?(:manage_users, :manage_reports) && role.overrides?(record.user_role)
  end

  def memorialize?
    role.can?(:delete_user_data) && role.overrides?(record.user_role) && !record.instance_actor?
  end

  def unblock_email?
    role.can?(:manage_users)
  end

  # Furstodon: verification badge, local accounts only
  def update_badge?
    role.can?(:manage_users) && record.local? && !record.instance_actor?
  end

  # Furstodon: edit the display name and bio of a local account
  def update_profile?
    role.can?(:manage_users) && record.local? && !record.instance_actor? && role.overrides?(record.user_role)
  end

  # Furstodon: remove the local name tag of a local account
  def remove_name_tag?
    role.can?(:manage_users) && record.local?
  end

  # Furstodon: reset the local commission status of a local account
  def reset_commission?
    role.can?(:manage_users) && record.local?
  end

  # Furstodon: bar a local account from creating local events
  # Furstodon: see Furstodon::StoryModerationService
  def lift_story_ban?
    role.can?(:manage_settings)
  end

  def manage_event_creation_block?
    role.can?(:manage_users) && record.local? && !record.instance_actor?
  end

  def review?
    role.can?(:manage_taxonomies)
  end

  def feature?
    record.featureable_by?(current_account) && !current_account.blocking?(record) && !current_account.blocked_by?(record)
  end

  def index_collections?
    current_account.nil? || !record.blocking_or_domain_blocking?(current_account)
  end

  def index_featured_in_collections?
    current_account.id == record.id
  end
end
