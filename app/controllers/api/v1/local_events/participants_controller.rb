# frozen_string_literal: true

# Furstodon: who is interested in or going to a local event. Accounts that
# turned off showing their events are left out (except for themselves), but
# still count towards the totals.
class Api::V1::LocalEvents::ParticipantsController < Api::BaseController
  include Authorization
  include LocalEventsFeatureConcern
  include LocalEventsApiConcern

  LIMIT = 80

  before_action -> { doorkeeper_authorize! :read }
  before_action :require_user!
  before_action :set_local_event

  after_action :verify_authorized

  def index
    authorize @local_event, :participants?

    participations = @local_event.participations
      .joins(:account)
      .merge(Account.without_suspended)
      .where('accounts.show_local_events = TRUE OR local_event_participations.account_id = ?', current_account.id)
      .includes(:account)
      .order(created_at: :asc, id: :asc)
      .limit(LIMIT)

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
