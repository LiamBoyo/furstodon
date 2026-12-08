# frozen_string_literal: true

# Furstodon: local, non-federated events.
class Api::V1::LocalEventsController < Api::BaseController
  include Authorization
  include LocalEventsFeatureConcern
  include LocalEventsApiConcern

  DEFAULT_LIMIT = 20
  MAX_LIMIT = 40
  SCOPES = %w(upcoming mine invited feed).freeze
  FEED_LIMIT = 6

  rescue_from ActiveRecord::RecordInvalid do |e|
    render json: { error: ValidationErrorFormatter.new(e).as_json }, status: 422
  end

  before_action -> { authorize_if_got_token! :read }, only: [:show]
  before_action -> { doorkeeper_authorize! :read }, only: [:index]
  before_action -> { doorkeeper_authorize! :write }, only: [:create, :update, :destroy]
  before_action :require_user!, except: [:show]
  before_action :set_local_event, only: [:show, :update, :destroy]

  after_action :verify_authorized

  def index
    authorize LocalEvent, :index?

    events = scoped_events.offset(offset_param).limit(events_limit).to_a

    render json: events, each_serializer: REST::LocalEventSerializer, **serializer_options_for(events)
  end

  def show
    authorize @local_event, :show?

    render_local_event(@local_event)
  end

  def create
    authorize LocalEvent, :create?

    @local_event = create_with_unique_slug

    render_local_event(@local_event)
  end

  def update
    authorize @local_event, :update?

    @local_event.update!(local_event_params)

    render_local_event(@local_event)
  end

  def destroy
    authorize @local_event, :destroy?

    @local_event.destroy!

    render_empty
  end

  private

  def scoped_events
    events = case params[:scope].presence_in(SCOPES) || 'upcoming'
             when 'mine'
               current_account.local_events.order(starts_at: :desc, id: :desc)
             when 'invited'
               LocalEvent
                 .private_visibility
                 .not_hidden
                 .with_available_organizer
                 .upcoming
                 .where(id: current_account.local_event_invitations.select(:local_event_id))
                 .where.not(account_id: blocking_account_ids)
                 .chronological
             when 'feed'
               feed_events
             else
               LocalEvent
                 .listed_publicly
                 .upcoming
                 .where.not(account_id: blocking_account_ids)
                 .chronological
             end

    # preload, not includes: the feed's ORDER BY names other tables, which
    # would turn includes into a second JOIN of accounts
    events.preload(:account)
  end

  # Furstodon events-social: the home feed block. Events with followed
  # participants first (going counts twice), then the earliest.
  def feed_events
    score = LocalEventFollowedAttending.new(current_account).score
    events = LocalEvent.listed_publicly.upcoming.where.not(account_id: blocking_account_ids)
    events = events.order(Arel::Nodes::Descending.new(score)) unless score.nil?

    events.order(starts_at: :asc, id: :asc)
  end

  def events_limit
    limit = limit_param(DEFAULT_LIMIT, MAX_LIMIT)
    params[:scope] == 'feed' ? [limit, FEED_LIMIT].min : limit
  end

  def blocking_account_ids
    current_account.blocked_by_relationships.select(:account_id)
  end

  def create_with_unique_slug
    attempts = 0

    begin
      LocalEvent.create!(local_event_params.merge(account: current_account))
    rescue ActiveRecord::RecordNotUnique
      # Another event took the same slug between generation and insert
      attempts += 1
      retry if attempts < 3
      raise
    end
  end

  def local_event_params
    params.permit(:title, :short_tag, :description, :starts_at, :ends_at, :location, :url, :visibility)
  end

  def offset_param
    params[:offset].to_i.clamp(0, 10_000)
  end
end
