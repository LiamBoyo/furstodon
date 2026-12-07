# frozen_string_literal: true

# Furstodon: moderating local events (hide, unhide, delete). Every action is
# written to the audit log.
module Admin
  class LocalEventsController < BaseController
    include LocalEventsFeatureConcern

    PER_PAGE = 30
    FILTERS = %w(upcoming past hidden all).freeze

    before_action :set_local_event, except: :index

    def index
      authorize [:admin, :local_event], :index?

      @filter = params[:filter].presence_in(FILTERS) || 'upcoming'
      @local_events = filtered_local_events.includes(:account).page(params[:page]).per(PER_PAGE)
      @counts = LocalEvent.participant_counts(@local_events)
    end

    def show
      authorize [:admin, @local_event], :show?

      @counts = LocalEvent.participant_counts([@local_event])[@local_event.id]
    end

    def hide
      authorize [:admin, @local_event], :hide?

      unless @local_event.hidden?
        # Skip validations on purpose: an event that became invalid must
        # still be hideable.
        @local_event.update_attribute(:hidden_at, Time.now.utc)
        log_action :hide, @local_event
      end

      redirect_to admin_local_event_path(@local_event.id), notice: I18n.t('admin.local_events.hidden_msg')
    end

    def unhide
      authorize [:admin, @local_event], :hide?

      if @local_event.hidden?
        @local_event.update_attribute(:hidden_at, nil)
        log_action :unhide, @local_event
      end

      redirect_to admin_local_event_path(@local_event.id), notice: I18n.t('admin.local_events.unhidden_msg')
    end

    def destroy
      authorize [:admin, @local_event], :destroy?

      @local_event.destroy!
      log_action :destroy, @local_event

      redirect_to admin_local_events_path, notice: I18n.t('admin.local_events.destroyed_msg')
    end

    private

    def set_local_event
      @local_event = LocalEvent.find(params[:id])
    end

    def filtered_local_events
      scope = LocalEvent.all
      scope = scope.where(account_id: params[:account_id]) if params[:account_id].present?

      case @filter
      when 'upcoming'
        scope.upcoming.chronological
      when 'past'
        scope.where.not(id: LocalEvent.upcoming.select(:id)).order(starts_at: :desc, id: :desc)
      when 'hidden'
        scope.where.not(hidden_at: nil).order(hidden_at: :desc, id: :desc)
      else
        scope.order(starts_at: :desc, id: :desc)
      end
    end
  end
end
