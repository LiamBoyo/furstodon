# frozen_string_literal: true

# Furstodon: REST representation of a local event. There is deliberately no
# ActivityPub serializer for local events.
#
# Options:
#   counts:         LocalEvent.participant_counts result, to avoid N+1 queries
#   participations: { event id => status } for the current account
#   profile_participations: { event id => status } for the account whose
#                   profile lists the events; adds profile_participation
class REST::LocalEventSerializer < ActiveModel::Serializer
  attributes :id, :slug, :title, :short_tag, :description, :starts_at, :ends_at,
             :location, :url, :visibility, :hidden, :ended,
             :interested_count, :going_count, :participants_count,
             :participation, :created_at, :updated_at

  attribute :profile_participation, if: -> { instance_options.key?(:profile_participations) }

  # Furstodon name tags: the text a tag taken from this event would show
  # (nil when it cannot give one), and whether the current account shows it
  attribute :name_tag_text, if: -> { NameTagsFeature.enabled? }
  attribute :in_my_name_tag, if: -> { NameTagsFeature.enabled? }

  belongs_to :account, serializer: REST::AccountSerializer

  def id
    object.id.to_s
  end

  def hidden
    object.hidden?
  end

  def ended
    object.ended?
  end

  def interested_count
    counts['interested']
  end

  def going_count
    counts['going']
  end

  # What the "interested" figure on the card shows: interested + going
  def participants_count
    counts['interested'] + counts['going']
  end

  def participation
    return nil if current_user.nil?

    if instance_options.key?(:participations)
      instance_options[:participations][object.id]
    else
      object.participations.find_by(account_id: current_user.account_id)&.status
    end
  end

  def name_tag_text
    object.hidden? ? nil : Account.event_name_tag_text(object)
  end

  def in_my_name_tag
    account = current_user&.account
    account.present? && account.name_tag_local_event_id == object.id && account.name_tag_active?
  end

  def profile_participation
    instance_options[:profile_participations][object.id]
  end

  private

  def counts
    @counts ||= instance_options.dig(:counts, object.id) || LocalEvent.participant_counts([object])[object.id]
  end
end
