# frozen_string_literal: true

# Furstodon: the current account's two private story lists, close_friends and
# hidden. Only their owner ever reaches them; listed accounts are never told.
class Api::V1::Furstodon::StoryLists::BaseController < Api::BaseController
  include StoriesApiConcern

  before_action -> { doorkeeper_authorize! :read }, if: -> { request.get? || request.head? }
  before_action -> { doorkeeper_authorize! :write }, unless: -> { request.get? || request.head? }
  before_action :require_user!
  before_action :require_stories!

  private

  def list_type
    params[:list_type]
  end

  def entries
    StoryAudienceEntry.where(account_id: current_account.id, list_type: list_type)
  end

  # Ids among the given accounts that follow the current account
  def follower_ids(account_ids)
    Follow.where(account_id: account_ids, target_account_id: current_account.id).pluck(:account_id).to_set
  end
end
