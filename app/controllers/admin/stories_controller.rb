# frozen_string_literal: true

# Furstodon: moderating reported stories. Only stories that were reported (or
# are under legal hold) can be opened here: staff do not get to browse other
# people's private stories. Works whatever FURSTODON_STORIES_ENABLED says, so
# reports can still be handled after stories are switched off.
#
# The preview is blurred until someone asks to see it, which is logged.
module Admin
  class StoriesController < BaseController
    PER_PAGE = 30
    FILTERS = %w(open frozen legal_hold all).freeze
    OPERATIONS = %w(delete warn ban legal_hold).freeze

    before_action :set_story, except: :index
    before_action -> { response.headers['Cache-Control'] = 'private, no-store' }

    rescue_from ::Furstodon::StoryModerationService::ReasonMissingError do
      flash.now[:alert] = I18n.t('furstodon.stories.admin.reason_missing', count: ::Furstodon::StoryModerationService::REASON_MIN_LENGTH)
      load_details
      render :show, status: 422
    end

    def index
      authorize :story, :index?

      @filter = params[:filter].presence_in(FILTERS) || 'open'
      @stories = filtered_stories.includes(:account).page(params[:page]).per(PER_PAGE)
      @report_counts = StoryReport.where(story_id: @stories.map(&:id)).group(:story_id).count
      @urgent_ids = urgent_stories.where(id: @stories.map(&:id)).ids
    end

    def show
      authorize @story, :show?
      load_details
    end

    def reveal
      authorize @story, :show?

      log_action :reveal_media, @story
      @revealed = true
      load_details
      render :show
    end

    def media
      authorize @story, :show?

      prefix = @story.legal_hold_until.present? ? StoriesStorage::HOLD_PREFIX : StoriesStorage::LIVE_PREFIX
      signed_url = StoriesStorage.signed_url(@story.image_storage_token, prefix: prefix)
      return redirect_to(signed_url, allow_other_host: true) if signed_url

      data = StoriesStorage.read_media(@story.image_storage_token, prefix: prefix)
      raise ActiveRecord::RecordNotFound if data.nil?

      send_data data, type: 'image/jpeg', disposition: 'inline'
      response.headers['Cache-Control'] = 'private, no-store'
    end

    def dismiss
      authorize @story, :dismiss?

      service.dismiss!(@story)
      redirect_to admin_stories_path, notice: I18n.t('furstodon.stories.admin.dismissed_msg')
    end

    def moderate
      operation = params[:operation].presence_in(OPERATIONS)
      raise ActionController::BadRequest if operation.nil?

      authorize @story, operation == 'legal_hold' ? :legal_hold? : :moderate?
      perform(operation)

      redirect_to admin_story_path(@story.id), notice: I18n.t("furstodon.stories.admin.#{operation}_msg")
    end

    private

    def perform(operation)
      case operation
      when 'delete'
        service.delete!(@story, reason: params[:reason], strike: params[:strike] == '1')
      when 'warn'
        service.warn!(@story, reason: params[:reason])
      when 'ban'
        service.ban!(@story.account, reason: params[:reason], story: @story)
      when 'legal_hold'
        service.legal_hold!(@story, reason: params[:reason])
      end
    end

    def service
      ::Furstodon::StoryModerationService.new(current_account)
    end

    def set_story
      @story = moderated_stories.find(params[:id])
    end

    def load_details
      @reports = @story.reports.includes(:account).order(id: :desc).to_a
      @eligible_reporter_ids = ::Furstodon::StoryFreezeService.eligible_reporters.where(id: @reports.map(&:account_id)).ids
      @tagged_accounts = Account.where(id: @story.tags.select(:account_id)).order(:username).to_a
    end

    def moderated_stories
      Story.where(id: StoryReport.select(:story_id)).or(Story.where.not(legal_hold_until: nil))
    end

    def open_reports
      StoryReport.joins(:report).merge(Report.unresolved)
    end

    def urgent_stories
      Story.where(id: open_reports.merge(Report.legal).select(:story_id))
    end

    def filtered_stories
      scope = moderated_stories
      scope = scope.where(account_id: params[:account_id]) if params[:account_id].present?

      case @filter
      when 'open'
        urgent_first(scope.where(id: open_reports.select(:story_id)))
      when 'frozen'
        scope.where.not(frozen_at: nil).order(frozen_at: :desc, id: :desc)
      when 'legal_hold'
        scope.where(legal_hold_until: Time.now.utc..).order(legal_hold_until: :asc, id: :desc)
      else
        scope.order(id: :desc)
      end
    end

    # Reports about illegal content come before everything else
    def urgent_first(scope)
      scope.in_order_of(:id, urgent_stories.order(id: :desc).limit(PER_PAGE).ids, filter: false).order(id: :desc)
    end
  end
end
