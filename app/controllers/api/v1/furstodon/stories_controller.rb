# frozen_string_literal: true

# Furstodon: stories, see StoriesFeature. Everything is local: nothing here
# creates or sends ActivityPub activities.
class Api::V1::Furstodon::StoriesController < Api::BaseController
  include StoriesApiConcern

  before_action -> { doorkeeper_authorize! :read }, only: [:show, :tray]
  before_action -> { doorkeeper_authorize! :write }, only: [:create, :destroy]
  before_action :require_user!
  before_action :require_stories!
  before_action :set_accessible_story, only: :show
  before_action :set_own_story, only: :destroy

  # The two sections are separate arrays in a fixed order; no parameter
  # changes it (see Furstodon::StoryTray)
  def tray
    tray = ::Furstodon::StoryTray.new(current_account, show_discovery: current_user.settings['stories.show_discovery'])

    render json: {
      own: own_section,
      following: tray.following.map { |group| serialize_group(group) },
      discover: tray.discover.map { |group| serialize_group(group) },
    }
  end

  def show
    render_story(@story)
  end

  def create
    service = ::Furstodon::CreateStoryService.new
    story = service.call(current_account, story_params, tag_account_ids: tag_account_ids)

    render_story(story)
  ensure
    response.headers.merge!(service.rate_limiter.to_headers) if service&.rate_limiter
  end

  def destroy
    ::Furstodon::DeleteStoryService.new.call(current_account, @story)

    render_empty
  end

  private

  def own_section
    stories = Story.accessible_by(current_account).where(account_id: current_account.id).order(:id)
    limits = ::Furstodon::StoriesRateLimiter.new(current_account, family: :stories).to_headers

    {
      stories: stories.map { |story| { id: story.id.to_s, created_at: story.created_at, under_review: story.frozen_for_review? } },
      can_post: current_account.stories_banned_at.nil?,
      can_post_public: !current_account.badge_unverified?,
      remaining: limits['X-RateLimit-Remaining'].to_i,
      resets_at: limits['X-RateLimit-Reset'],
    }
  end

  def serialize_group(group)
    {
      account: serialize_account(group.account),
      unseen_count: group.unseen_count,
      tagged: group.tagged,
      stories: group.stories.map { |story| { id: story.id.to_s, created_at: story.created_at, seen: story.seen_by_viewer } },
    }
  end

  def story_params
    params.permit(*::Furstodon::CreateStoryService::PERMITTED_ATTRIBUTES)
  end

  def tag_account_ids
    params.permit(tag_account_ids: [])[:tag_account_ids]
  end
end
