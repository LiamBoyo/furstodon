# frozen_string_literal: true

# Furstodon: how many accounts are on a list, and how many of them still
# follow the owner. The editor warns when nobody would see the story.
class Api::V1::Furstodon::StoryLists::SummariesController < Api::V1::Furstodon::StoryLists::BaseController
  def show
    ids = entries.joins(:target_account).merge(Account.without_suspended).pluck(:target_account_id)

    render json: { count: ids.size, following_count: follower_ids(ids).size, limit: StoryAudienceEntry::MAX_ENTRIES }
  end
end
