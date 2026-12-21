# frozen_string_literal: true

# Furstodon: shared by every stories endpoint. When stories are off for the
# current user, or they may not see the story, the answer is always the same
# 404, so neither the feature nor a story's existence is revealed.
module StoriesApiConcern
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::RecordInvalid do |e|
      render json: ValidationErrorFormatter.new(e).as_json, status: 422
    end

    # Signed URLs and private lists must never be kept by a cache
    before_action -> { response.headers['Cache-Control'] = 'private, no-store' }
  end

  private

  def require_stories!
    raise ActiveRecord::RecordNotFound unless StoriesFeature.usable_by?(current_user)
  end

  # Another account's story, as decided by Story.visible_to
  def set_visible_story
    @story = Story.visible_to(current_account).find(params[:story_id] || params[:id])
  end

  # The same, plus the current account's own stories
  def set_accessible_story
    @story = Story.accessible_by(current_account).find(params[:story_id] || params[:id])
  end

  def set_own_story
    @story = Story.accessible_by(current_account).where(account_id: current_account.id).find(params[:story_id] || params[:id])
  end

  def render_story(story, status: 200)
    render json: story, serializer: REST::Furstodon::StorySerializer, status: status
  end

  def serialize_account(account)
    REST::AccountSerializer.new(account, scope: current_user, scope_name: :current_user).as_json
  end
end
