# frozen_string_literal: true

# Furstodon: the upcoming public events an account is interested in or going
# to, for the "Events" section of its profile. Private events are never
# listed, not even to invited viewers.
class Api::V1::Accounts::LocalEventsController < Api::V1::Accounts::BaseController
  include LocalEventsFeatureConcern
  include LocalEventsApiConcern

  LIMIT = 10

  before_action -> { doorkeeper_authorize! :read }
  before_action :require_user!
  before_action :set_account

  def index
    events = listed? ? upcoming_events : []

    render json: events,
           each_serializer: REST::LocalEventSerializer,
           profile_participations: profile_participations_for(events),
           **serializer_options_for(events)
  end

  private

  def listed?
    @account.local? &&
      !@account.unavailable? &&
      @account.show_local_events? &&
      !@account.blocking?(current_account)
  end

  def upcoming_events
    LocalEvent
      .listed_publicly
      .upcoming
      .where(id: @account.local_event_participations.select(:local_event_id))
      .where.not(account_id: current_account.blocked_by_relationships.select(:account_id))
      .chronological
      .includes(:account)
      .limit(LIMIT)
      .to_a
  end

  # @return [Hash{Integer => String}] event id => the profile owner's status
  def profile_participations_for(events)
    return {} if events.empty?

    @account.local_event_participations.where(local_event_id: events.map(&:id)).pluck(:local_event_id, :status).to_h
  end
end
