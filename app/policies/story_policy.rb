# frozen_string_literal: true

# Furstodon: moderating reported stories. Who may SEE a story as a user is
# decided by Story::Visibility, not here.
class StoryPolicy < ApplicationPolicy
  def index?
    role.can?(:manage_reports)
  end

  def show?
    role.can?(:manage_reports)
  end

  def dismiss?
    role.can?(:manage_reports)
  end

  # Delete, strike or ban: not against staff of the same or a higher rank
  def moderate?
    role.can?(:manage_reports) && role.overrides?(record.account&.user_role)
  end

  def legal_hold?
    role.can?(:manage_settings)
  end
end
