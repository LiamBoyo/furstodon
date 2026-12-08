# frozen_string_literal: true

# Furstodon: shared lookup and rendering for the local events API.
module LocalEventsApiConcern
  extend ActiveSupport::Concern

  private

  # Looks an event up by slug and answers 404 unless the current user may
  # see it, so a private event's existence is never revealed.
  def set_local_event
    @local_event = LocalEvent.includes(:account).find_by!(slug: params[:local_event_slug] || params[:slug])

    raise ActiveRecord::RecordNotFound unless LocalEventPolicy.new(current_account, @local_event).show?
  end

  def render_local_event(event)
    render json: event, serializer: REST::LocalEventSerializer, **serializer_options_for([event])
  end

  def serializer_options_for(events)
    options = { counts: LocalEvent.participant_counts(events) }

    if current_account
      options[:participations] = LocalEventParticipation
        .where(account_id: current_account.id, local_event_id: events.map(&:id))
        .pluck(:local_event_id, :status)
        .to_h
      options[:followed_attending] = LocalEventFollowedAttending.new(current_account).summaries(events)
    end

    options
  end
end
