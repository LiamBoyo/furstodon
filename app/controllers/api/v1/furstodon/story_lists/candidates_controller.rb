# frozen_string_literal: true

# Furstodon: followers that can still be added to the close friends list.
# Only that list has candidates: any local account can be hidden.
class Api::V1::Furstodon::StoryLists::CandidatesController < Api::V1::Furstodon::StoryLists::BaseController
  LIMIT = 40

  def index
    raise ActiveRecord::RecordNotFound unless list_type == 'close_friends'

    render json: candidates.map { |account| serialize_account(account) }
  end

  private

  def candidates
    scope = Account.local.without_suspended
      .where(id: Follow.where(target_account_id: current_account.id).select(:account_id))
      .where.not(id: entries.select(:target_account_id))

    query = params[:q].to_s.strip.delete_prefix('@')
    if query.present?
      pattern = "%#{Account.sanitize_sql_like(query)}%"
      scope = scope.where('accounts.username ILIKE :pattern OR accounts.display_name ILIKE :pattern', pattern: pattern)
    end

    scope.order(:username).limit(LIMIT)
  end
end
