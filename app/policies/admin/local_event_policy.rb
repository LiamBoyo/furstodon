# frozen_string_literal: true

# Furstodon: moderating local events in the admin panel.
class Admin::LocalEventPolicy < ApplicationPolicy
  def index?
    role.can?(:manage_reports)
  end

  def show?
    role.can?(:manage_reports)
  end

  def hide?
    role.can?(:manage_reports)
  end

  def destroy?
    role.can?(:manage_reports)
  end
end
