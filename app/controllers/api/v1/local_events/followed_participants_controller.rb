# frozen_string_literal: true

# Furstodon: the accounts the current user follows that are going to or
# interested in a public local event (see LocalEventFollowedAttending).
class Api::V1::LocalEvents::FollowedParticipantsController < Api::BaseController
  include Authorization
  include LocalEventsFeatureConcern
  include LocalEventsApiConcern

  before_action -> { doorkeeper_authorize! :read }
  before_action :require_user!
  before_action :set_local_event

  after_action :verify_authorized

  def index
    authorize @local_event, :participants?

    participations = LocalEventFollowedAttending.new(current_account).participants(@local_event)

    render json: participations.map { |participation| serialized_participant(participation) }
  end

  private

  def serialized_participant(participation)
    {
      status: participation.status,
      account: REST::AccountSerializer.new(participation.account, scope: current_user, scope_name: :current_user).as_json,
    }
  end
end
