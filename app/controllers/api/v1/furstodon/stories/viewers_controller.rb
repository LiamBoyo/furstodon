# frozen_string_literal: true

# Furstodon: who has seen a story, newest first. Only for its author and only
# while the story is live; 404 for everyone else.
class Api::V1::Furstodon::Stories::ViewersController < Api::BaseController
  include StoriesApiConcern

  LIMIT = 200

  before_action -> { doorkeeper_authorize! :read }
  before_action :require_user!
  before_action :require_stories!
  before_action :set_own_story

  def index
    views = StoryView.countable_for(@story)
    recent = views.includes(:account).order(id: :desc).limit(LIMIT)

    render json: { count: views.count, accounts: recent.map { |view| serialize_account(view.account) } }
  end
end
