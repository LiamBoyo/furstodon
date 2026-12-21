# frozen_string_literal: true

# Furstodon: a local-only commission status on the profile ("open" or
# "closed"; NULL means hidden, and then nothing is shown), with an optional
# plain-text note and an optional http(s) link.
#
# The status lives in columns on the account row, so serializing an account
# needs no extra query. It is exposed through REST::AccountSerializer only
# and never federates. Input is normalized and validated by
# Form::CommissionSettings.
module Account::Commission
  extend ActiveSupport::Concern

  NOTE_LENGTH_LIMIT = 200
  URL_LENGTH_LIMIT = 500
  # The only link targets that are ever rendered
  SAFE_URL_FORMAT = %r{\Ahttps?://}i

  CLEARED_ATTRIBUTES = {
    commission_status: nil,
    commission_note: nil,
    commission_url: nil,
  }.freeze

  included do
    enum :commission_status, { open: 1, closed: 2 }, prefix: :commission
  end

  class_methods do
    # Plain text on one line: control and bidirectional formatting characters
    # become spaces, runs of whitespace collapse, blank becomes nil
    # @return [String, nil]
    def normalize_commission_note(value)
      value.to_s
        .gsub(LocalEvent::UNSAFE_TEXT_CHARACTERS, ' ')
        .gsub(/[[:space:]]+/, ' ')
        .strip
        .presence
    end
  end

  # Whether there is a status to show ("hidden" is stored as NULL)
  def commission_visible?
    commission_status.present?
  end

  # The link when it may be used as a link target (http or https), nil otherwise
  def commission_safe_url
    commission_url if commission_url.present? && SAFE_URL_FORMAT.match?(commission_url)
  end

  # Validations and callbacks are skipped on purpose, so an unrelated invalid
  # field on an old account cannot block the change.
  # @param status [String, nil] 'open', 'closed', or nil for hidden
  # @param note [String, nil] already normalized and validated
  # @param url [String, nil] already validated
  def set_commission!(status:, note:, url:)
    update_columns(commission_status: status, commission_note: note, commission_url: url)
  end

  def clear_commission!
    update_columns(CLEARED_ATTRIBUTES)
  end
end
