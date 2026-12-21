# frozen_string_literal: true

# == Schema Information
#
# Table name: story_views
#
#  id         :bigint(8)        not null, primary key
#  created_at :datetime         not null
#  account_id :bigint(8)        not null
#  story_id   :bigint(8)        not null
#

# Furstodon: one row per account that has seen a story. Only the story's
# author may list them, and only while the story is live; rows are purged as
# soon as the story expires. Never serialized anywhere else.
class StoryView < ApplicationRecord
  belongs_to :story, inverse_of: :views
  belongs_to :account

  # The views the author gets to see and count: suspended accounts and, in
  # either direction, blocked ones are left out
  def self.countable_for(story)
    where(story_id: story.id)
      .joins(:account)
      .merge(Account.without_suspended)
      .where.not(account_id: Block.where(account_id: story.account_id).select(:target_account_id))
      .where.not(account_id: Block.where(target_account_id: story.account_id).select(:account_id))
  end

  # Idempotent: a second view of the same story adds nothing.
  # The author's own views are never recorded.
  def self.record!(story, account)
    return if story.account_id == account.id

    insert({ story_id: story.id, account_id: account.id, created_at: Time.now.utc }, unique_by: :index_story_views_on_story_id_and_account_id)
  end
end
