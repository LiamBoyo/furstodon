# frozen_string_literal: true

# Furstodon: records that the current account has seen a story. Idempotent.
class Api::V1::Furstodon::Stories::ViewsController < Api::BaseController
  include StoriesApiConcern

  before_action -> { doorkeeper_authorize! :write }
  before_action :require_user!
  before_action :require_stories!
  before_action :set_visible_story

  def create
    StoryView.record!(@story, current_account)

    render_empty
  end
end
