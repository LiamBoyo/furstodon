# frozen_string_literal: true

# Furstodon: mark a local event as "interested" or "going", or clear the mark.
class Api::V1::LocalEvents::ParticipationsController < Api::BaseController
  include Authorization
  include LocalEventsFeatureConcern
  include LocalEventsApiConcern

  before_action -> { doorkeeper_authorize! :write }
  before_action :require_user!
  before_action :set_local_event

  after_action :verify_authorized

  def create
    authorize @local_event, :participate?

    status = params[:status].to_s
    return render json: { error: 'Unknown participation status' }, status: 422 unless LocalEventParticipation.statuses.key?(status)

    participation = @local_event.participations.find_or_initialize_by(account: current_account)
    participation.update!(status: status)

    render_local_event(@local_event)
  rescue ActiveRecord::RecordNotUnique
    # A concurrent request created the row first: just apply the status
    @local_event.participations.find_by!(account: current_account).update!(status: status)
    render_local_event(@local_event)
  end

  def destroy
    authorize @local_event, :show?

    LocalEvent.transaction do
      @local_event.participations.where(account: current_account).delete_all
      # A name tag taken from the event needs the mark
      Account.clear_event_name_tags(@local_event.id, account_ids: [current_account.id])
    end

    render_local_event(@local_event)
  end
end
