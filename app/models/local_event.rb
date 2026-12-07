# frozen_string_literal: true

# == Schema Information
#
# Table name: local_events
#
#  id          :bigint(8)        not null, primary key
#  description :text             default(""), not null
#  ends_at     :datetime
#  hidden_at   :datetime
#  location    :string           default(""), not null
#  short_tag   :string
#  slug        :string           not null
#  starts_at   :datetime         not null
#  title       :string           not null
#  url         :string
#  visibility  :integer          default("public"), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint(8)        not null
#

# Furstodon: an event that only exists on this server. It is not a status,
# has no ActivityPub representation and is never delivered to other servers.
class LocalEvent < ApplicationRecord
  TITLE_LENGTH_LIMIT = 100
  DESCRIPTION_LENGTH_LIMIT = 5_000
  LOCATION_LENGTH_LIMIT = 255
  URL_LENGTH_LIMIT = 2_048
  SLUG_LENGTH_LIMIT = 80
  SHORT_TAG_LENGTH_LIMIT = 12
  # The name tag prefix, which is added when the tag is shown
  NAME_TAG_PREFIX = "\u{1F51C}"
  # Control characters and bidirectional formatting characters, which could
  # be used to garble the surrounding text
  UNSAFE_TEXT_CHARACTERS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/
  UPCOMING_PER_ACCOUNT_LIMIT = 20
  RESERVED_SLUGS = %w(new edit).freeze
  SLUG_FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/
  SAFE_URL_FORMAT = %r{\Ahttps?://}i
  # Changes that affect the name tags taken from an event
  NAME_TAG_ATTRIBUTES = %w(title short_tag starts_at ends_at visibility hidden_at slug).freeze

  belongs_to :account

  has_many :participations, class_name: 'LocalEventParticipation', inverse_of: :local_event, dependent: :delete_all
  has_many :invitations, class_name: 'LocalEventInvitation', inverse_of: :local_event, dependent: :delete_all

  enum :visibility, { public: 0, private: 1 }, suffix: :visibility, validate: true

  # Explicit nulls from the API become empty strings, as the columns are NOT NULL
  normalizes :description, :location, with: ->(value) { value.to_s.strip }, apply_to_nil: true
  normalizes :title, with: ->(value) { value.strip }
  normalizes :url, with: ->(value) { value.strip.presence }
  normalizes :short_tag, with: ->(value) { normalize_short_tag(value) }

  before_validation :generate_slug, on: :create

  # Furstodon name tags: keep the tags taken from this event in line with it
  after_update_commit :sync_name_tags, if: :name_tag_relevant_change?
  after_destroy_commit :clear_name_tags

  validates :title, presence: true, length: { maximum: TITLE_LENGTH_LIMIT }
  validates :description, length: { maximum: DESCRIPTION_LENGTH_LIMIT }
  validates :location, length: { maximum: LOCATION_LENGTH_LIMIT }
  validates :short_tag, length: { maximum: SHORT_TAG_LENGTH_LIMIT }, allow_nil: true
  validates :url, url: true, length: { maximum: URL_LENGTH_LIMIT }, allow_nil: true
  validates :starts_at, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: SLUG_FORMAT }, exclusion: { in: RESERVED_SLUGS }
  validate :ends_after_start
  validate :organizer_is_local, on: :create
  validate :organizer_below_upcoming_limit, on: :create

  scope :not_hidden, -> { where(hidden_at: nil) }
  scope :with_available_organizer, -> { joins(:account).merge(Account.without_suspended) }
  # Not over yet: has not ended, or (without an end time) has not started
  scope :upcoming, ->(now = Time.now.utc) { where('local_events.starts_at >= :now OR local_events.ends_at >= :now', now: now) }
  scope :chronological, -> { order(starts_at: :asc, id: :asc) }
  scope :listed_publicly, -> { public_visibility.not_hidden.with_available_organizer }

  def hidden?
    hidden_at.present?
  end

  def ended?(now = Time.now.utc)
    (ends_at || starts_at) < now
  end

  def invited?(account)
    return false if account.nil?

    invitations.exists?(account_id: account.id)
  end

  # The URL when it may be used as a link target (http or https), nil otherwise
  def safe_url
    url if url.present? && SAFE_URL_FORMAT.match?(url)
  end

  def to_log_human_identifier
    title
  end

  # Participant counts by status, ignoring suspended or deleted accounts
  # @param events [Array<LocalEvent>, ActiveRecord::Relation]
  # @return [Hash{Integer => Hash{String => Integer}}] event id => { 'interested' => n, 'going' => n }
  def self.participant_counts(events)
    ids = events.map(&:id)
    counts = ids.index_with { { 'interested' => 0, 'going' => 0 } }
    return counts if ids.empty?

    LocalEventParticipation
      .where(local_event_id: ids)
      .joins(:account)
      .merge(Account.without_suspended)
      .group(:local_event_id, :status)
      .count
      .each { |(event_id, status), count| counts[event_id][status] = count }

    counts
  end

  # Plain text on one line: without control or bidirectional formatting
  # characters and the name tag prefix, whitespace collapsed; nil when blank.
  def self.normalize_short_tag(value)
    value.to_s
      .gsub(UNSAFE_TEXT_CHARACTERS, ' ')
      .delete(NAME_TAG_PREFIX)
      .gsub(/[[:space:]]+/, ' ')
      .strip
      .presence
  end

  # Turns a title into a slug: lowercase ASCII, digits and single dashes.
  def self.slug_base_for(title)
    base = I18n.transliterate(title.to_s, locale: :en).parameterize[0, SLUG_LENGTH_LIMIT].to_s.delete_suffix('-')
    base = 'event' if base.blank?
    base = "#{base}-event" if RESERVED_SLUGS.include?(base)
    base
  end

  private

  def name_tag_relevant_change?
    saved_changes.keys.intersect?(NAME_TAG_ATTRIBUTES)
  end

  def sync_name_tags
    Account.sync_event_name_tags(self)
  end

  def clear_name_tags
    Account.clear_event_name_tags(id)
  end

  def generate_slug
    return if slug.present? || title.blank?

    base = self.class.slug_base_for(title)
    taken = self.class.where(slug: base).or(self.class.where('slug LIKE ?', "#{self.class.sanitize_sql_like(base)}-%")).pluck(:slug).to_set

    self.slug = if taken.exclude?(base)
                  base
                else
                  suffix = (2..(taken.size + 2)).find { |n| taken.exclude?("#{base}-#{n}") }
                  "#{base}-#{suffix}"
                end
  end

  def ends_after_start
    return if starts_at.blank? || ends_at.blank?

    errors.add(:ends_at, :before_start) if ends_at < starts_at
  end

  def organizer_is_local
    errors.add(:account, :invalid) if account.present? && !account.local?
  end

  def organizer_below_upcoming_limit
    return if account.nil?

    errors.add(:base, :upcoming_limit_reached, count: UPCOMING_PER_ACCOUNT_LIMIT) if self.class.where(account_id: account.id).upcoming.count >= UPCOMING_PER_ACCOUNT_LIMIT
  end
end
