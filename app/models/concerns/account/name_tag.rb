# frozen_string_literal: true

# Furstodon: a local-only name tag shown after the display name, either taken
# from a local event the account marked as "interested" or "going" ("🔜 MFF",
# linking to the event while it is public) or a custom plain text.
#
# The tag lives in columns on the account row, so serializing an account
# needs no extra query. It is exposed through REST::AccountSerializer only
# and never federates. Expiry is checked when the tag is shown, so expired
# tags need no background job.
module Account::NameTag
  extend ActiveSupport::Concern

  CUSTOM_TEXT_LENGTH_LIMIT = 20
  EVENT_TEXT_LENGTH_LIMIT = LocalEvent::SHORT_TAG_LENGTH_LIMIT
  # An event tag disappears this long after the event ends
  EVENT_EXPIRY_GRACE = 1.day
  # The latest expiry a custom tag may have
  CUSTOM_EXPIRY_LIMIT = 1.year
  TRUNCATION_MARK = '…'

  CLEARED_ATTRIBUTES = {
    name_tag_text: nil,
    name_tag_local_event_id: nil,
    name_tag_event_slug: nil,
    name_tag_expires_at: nil,
  }.freeze

  class_methods do
    # The text a tag taken from this event shows, nil when there is none.
    # A private event's title never ends up in a tag: only the short tag its
    # organizer chose. A public event falls back to its shortened title.
    # @param event [LocalEvent]
    # @return [String, nil]
    def event_name_tag_text(event)
      return event.short_tag if event.short_tag.present?
      return nil unless event.public_visibility?

      truncate_name_tag_text(LocalEvent.normalize_short_tag(event.title), EVENT_TEXT_LENGTH_LIMIT)
    end

    # The columns of a tag taken from this event, nil when the event cannot
    # give one (hidden, or private without a short tag)
    # @param event [LocalEvent]
    # @return [Hash, nil]
    def event_name_tag_attributes(event)
      return nil if event.hidden?

      text = event_name_tag_text(event)
      return nil if text.blank?

      {
        name_tag_text: text,
        name_tag_local_event_id: event.id,
        # A private event is shown as plain text, without a link
        name_tag_event_slug: event.public_visibility? ? event.slug : nil,
        name_tag_expires_at: (event.ends_at || event.starts_at) + EVENT_EXPIRY_GRACE,
      }
    end

    # Brings the tags taken from this event in line with it, or removes them
    # when the event can no longer give one
    # @param event [LocalEvent]
    def sync_event_name_tags(event)
      attributes = event_name_tag_attributes(event)

      if attributes.nil?
        clear_event_name_tags(event.id)
      else
        where(name_tag_local_event_id: event.id).update_all(attributes)
      end
    end

    # @param event_id [Integer]
    # @param account_ids [Array<Integer>, ActiveRecord::Relation, nil] limit to these accounts
    def clear_event_name_tags(event_id, account_ids: nil)
      scope = where(name_tag_local_event_id: event_id)
      scope = scope.where(id: account_ids) unless account_ids.nil?
      scope.update_all(CLEARED_ATTRIBUTES)
    end

    # Shortens text to at most `limit` characters, the truncation mark
    # included, without splitting a grapheme cluster (e.g. an emoji)
    def truncate_name_tag_text(text, limit)
      return text if text.nil? || text.length <= limit

      kept = +''
      text.each_grapheme_cluster do |cluster|
        break if kept.length + cluster.length > limit - TRUNCATION_MARK.length

        kept << cluster
      end

      "#{kept.rstrip}#{TRUNCATION_MARK}"
    end
  end

  def name_tag_active?(now = Time.now.utc)
    name_tag_text.present? && (name_tag_expires_at.nil? || name_tag_expires_at > now)
  end

  # @return [Symbol, nil] :event, :custom, or nil without a tag
  def name_tag_source
    return nil if name_tag_text.blank?

    name_tag_local_event_id.present? ? :event : :custom
  end

  # Validations and callbacks are skipped on purpose, so an unrelated invalid
  # field on an old account cannot block the tag.
  # @param event [LocalEvent]
  # @return [Boolean] false when the event cannot give a tag
  def set_event_name_tag!(event)
    attributes = self.class.event_name_tag_attributes(event)
    return false if attributes.nil?

    update_columns(attributes)
    true
  end

  # @param text [String] already normalized and validated
  # @param expires_at [Time, nil]
  def set_custom_name_tag!(text, expires_at: nil)
    update_columns(CLEARED_ATTRIBUTES.merge(name_tag_text: text, name_tag_expires_at: expires_at))
  end

  def clear_name_tag!
    update_columns(CLEARED_ATTRIBUTES)
  end
end
