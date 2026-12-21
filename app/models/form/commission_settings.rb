# frozen_string_literal: true

# Furstodon: normalizes and validates the commission status an account sets
# for itself (see Account::Commission). Error messages are already localized,
# so the API can show them as they are.
class Form::CommissionSettings
  include ActiveModel::Model
  include ActiveModel::Attributes
  include ActiveModel::Attributes::Normalization

  STATUSES = %w(open closed hidden).freeze
  # Links belong in the link field: the note is plain text and is never
  # turned into a link, so text that looks like one is refused
  LINK_LIKE_TEXT = %r{https?://|(?<![[:alnum:]])www\.}i

  attribute :status, :string, default: 'hidden'
  attribute :note, :string
  attribute :url, :string

  normalizes :status, with: ->(value) { value.to_s.strip.downcase.presence || 'hidden' }, apply_to_nil: true
  normalizes :note, with: ->(value) { Account.normalize_commission_note(value) }
  normalizes :url, with: ->(value) { value.to_s.strip.presence }

  validate :validate_status
  validate :validate_note
  validate :validate_url

  # @param account [Account]
  # @return [Boolean]
  def save(account)
    return false unless valid?

    account.set_commission!(status: status == 'hidden' ? nil : status, note: note, url: url)
    true
  end

  private

  def validate_status
    errors.add(:status, I18n.t('commissions.errors.status_invalid')) unless STATUSES.include?(status)
  end

  def validate_note
    return if note.nil?

    errors.add(:note, I18n.t('commissions.errors.note_too_long', limit: Account::Commission::NOTE_LENGTH_LIMIT)) if note.length > Account::Commission::NOTE_LENGTH_LIMIT
    errors.add(:note, I18n.t('commissions.errors.note_has_link')) if LINK_LIKE_TEXT.match?(note)
  end

  def validate_url
    return if url.nil?

    if url.length > Account::Commission::URL_LENGTH_LIMIT
      errors.add(:url, I18n.t('commissions.errors.url_too_long', limit: Account::Commission::URL_LENGTH_LIMIT))
    elsif !valid_http_url?
      errors.add(:url, I18n.t('commissions.errors.url_invalid'))
    end
  end

  def valid_http_url?
    return false unless Account::Commission::SAFE_URL_FORMAT.match?(url)
    return false if url.match?(/[[:space:]]|[[:cntrl:]]/)

    parsed = Addressable::URI.parse(url)
    URLValidator::VALID_SCHEMES.include?(parsed.scheme&.downcase) && parsed.host.present?
  rescue Addressable::URI::InvalidURIError
    false
  end
end
