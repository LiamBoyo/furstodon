# frozen_string_literal: true

# Furstodon: the accounts on one of the current account's story lists.
# "following" is false for a listed account that no longer follows the owner:
# it stays on the close friends list but sees none of those stories.
class Api::V1::Furstodon::StoryLists::AccountsController < Api::V1::Furstodon::StoryLists::BaseController
  def index
    listed = entries.joins(:target_account).merge(Account.without_suspended).includes(:target_account).order(id: :desc).to_a
    followers = follower_ids(listed.map(&:target_account_id))

    render json: {
      limit: StoryAudienceEntry::MAX_ENTRIES,
      accounts: listed.map { |entry| serialize_entry(entry.target_account, followers) },
    }
  end

  def create
    account = Account.local.without_suspended.find(params[:account_id])
    entries.find_or_create_by!(target_account: account)

    render json: serialize_entry(account, follower_ids([account.id]))
  end

  def destroy
    entries.where(target_account_id: params[:id]).delete_all

    render_empty
  end

  private

  def serialize_entry(account, followers)
    { account: serialize_account(account), following: followers.include?(account.id) }
  end
end
