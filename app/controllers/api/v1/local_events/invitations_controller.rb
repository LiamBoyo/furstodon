# frozen_string_literal: true

# Furstodon: the organizer of a private local event decides who may see it.
# Invited accounts count as approved.
class Api::V1::LocalEvents::InvitationsController < Api::BaseController
  include Authorization
  include LocalEventsFeatureConcern
  include LocalEventsApiConcern

  rescue_from ActiveRecord::RecordInvalid do |e|
    render json: { error: ValidationErrorFormatter.new(e).as_json }, status: 422
  end

  before_action -> { doorkeeper_authorize! :read }, only: [:index]
  before_action -> { doorkeeper_authorize! :write }, only: [:create, :destroy]
  before_action :require_user!
  before_action :set_local_event

  after_action :verify_authorized

  def index
    authorize @local_event, :manage_invitations?

    accounts = Account.without_suspended.where(id: @local_event.invitations.select(:account_id)).order(:username)

    render json: accounts, each_serializer: REST::AccountSerializer
  end

  def create
    authorize @local_event, :manage_invitations?

    account = Account.local.without_suspended.find(params[:account_id])
    @local_event.invitations.find_or_create_by!(account: account) do |invitation|
      invitation.invited_by_account = current_account
    end

    render json: account, serializer: REST::AccountSerializer
  end

  def destroy
    authorize @local_event, :manage_invitations?

    LocalEvent.transaction do
      @local_event.invitations.where(account_id: params[:account_id]).delete_all
      # Without the invitation the account can no longer see the event
      @local_event.participations.where(account_id: params[:account_id]).delete_all
      Account.clear_event_name_tags(@local_event.id, account_ids: [params[:account_id]])
    end

    render_empty
  end
end
