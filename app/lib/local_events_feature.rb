# frozen_string_literal: true

# Furstodon: kill switch for local events, read from FURSTODON_EVENTS_ENABLED.
#
#   false  (default, also for unset or unknown values): events are off for
#          everyone; menu, card, web pages, admin pages and API are gone (404)
#   admins only signed-in accounts whose role can manage server settings
#          (the default Admin and Owner roles) see them
#   true   everyone
module LocalEventsFeature
  MODES = %w(false admins true).freeze

  module_function

  def mode
    value = ENV.fetch('FURSTODON_EVENTS_ENABLED', 'false').to_s.strip.downcase
    MODES.include?(value) ? value : 'false'
  end

  # @param user [User, nil]
  def enabled_for?(user)
    case mode
    when 'true'
      true
    when 'admins'
      admin?(user)
    else
      false
    end
  end

  def admin?(user)
    user.present? && user.role.present? && user.role.can?(:manage_settings)
  end
end
