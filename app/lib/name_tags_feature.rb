# frozen_string_literal: true

# Furstodon: kill switch for name tags ("🔜 MFF" after a display name), read
# from FURSTODON_NAME_TAGS_ENABLED.
#
#   false  (default, also for unset or unknown values): no tag is shown or
#          can be set; the API answers 404
#   admins tags are shown to everyone, but only accounts whose role can
#          manage server settings may set one. The switch acts on setting,
#          not on showing, because an account's JSON is rendered once for
#          every reader (e.g. in streaming payloads).
#   true   everyone may set a tag
module NameTagsFeature
  MODES = %w(false admins true).freeze

  module_function

  def mode
    value = ENV.fetch('FURSTODON_NAME_TAGS_ENABLED', 'false').to_s.strip.downcase
    MODES.include?(value) ? value : 'false'
  end

  # Whether tags are shown at all
  def enabled?
    mode != 'false'
  end

  # Whether this user may set a tag
  # @param user [User, nil]
  def settable_by?(user)
    case mode
    when 'true'
      user.present?
    when 'admins'
      LocalEventsFeature.admin?(user)
    else
      false
    end
  end
end
