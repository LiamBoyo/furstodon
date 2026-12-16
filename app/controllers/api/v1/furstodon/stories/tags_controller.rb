# frozen_string_literal: true

# Furstodon: a tagged account removes itself from a story.
class Api::V1::Furstodon::Stories::TagsController < Api::BaseController
  include StoriesApiConcern

  before_action -> { doorkeeper_authorize! :write }
  before_action :require_user!
  before_action :require_stories!
  before_action :set_visible_story

  def destroy
    @story.tags.where(account_id: current_account.id).delete_all

    render_empty
  end
end
