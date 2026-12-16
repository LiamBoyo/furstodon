# frozen_string_literal: true

# Furstodon: reports a story to the moderators of this server. Repeating a
# report changes nothing.
class Api::V1::Furstodon::Stories::ReportsController < Api::BaseController
  include StoriesApiConcern

  before_action -> { doorkeeper_authorize! :write }
  before_action :require_user!
  before_action :require_stories!
  before_action :set_visible_story

  def create
    ::Furstodon::ReportStoryService.new.call(
      current_account,
      @story,
      category: category,
      comment: params[:comment].to_s,
      rule_ids: (category == 'violation' ? Array(params[:rule_ids]).map(&:to_i) : nil)
    )

    render_empty
  end

  private

  def category
    value = params[:category].presence || 'other'
    raise Mastodon::ValidationError, I18n.t('furstodon.stories.errors.report_category') unless Report.categories.key?(value)

    value
  end
end
