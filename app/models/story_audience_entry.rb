# frozen_string_literal: true

# == Schema Information
#
# Table name: story_audience_entries
#
#  id                :bigint(8)        not null, primary key
#  created_at        :datetime         not null
#  list_type         :integer          not null
#  account_id        :bigint(8)        not null
#  target_account_id :bigint(8)        not null
#

# Furstodon: an entry on one of an account's private story lists.
#
#   close_friends  sees close-friends stories, but only while they still
#                  follow the owner; only followers can be added
#   hidden         never sees any of the owner's stories, whatever their
#                  visibility; always wins over close_friends
#
# Only the owner sees or manages these lists; the listed account is never
# told. Never serialized to anyone else, never federated.
class StoryAudienceEntry < ApplicationRecord
  MAX_ENTRIES = 150

  enum :list_type, { close_friends: 0, hidden: 1 }, validate: true

  belongs_to :account
  belongs_to :target_account, class_name: 'Account'

  validates :target_account_id, uniqueness: { scope: [:account_id, :list_type] }
  validate :validate_target, on: :create
  validate :validate_follower, on: :create, if: :close_friends?
  validate :validate_limit, on: :create

  after_create :leave_close_friends, if: :hidden?

  # Whether the listed account still follows the owner (close friends only
  # see stories while they do)
  def following?
    Follow.exists?(account_id: target_account_id, target_account_id: account_id)
  end

  private

  def validate_target
    return if target_account.nil?

    errors.add(:target_account, :invalid) if target_account_id == account_id || !target_account.local?
  end

  def validate_follower
    errors.add(:target_account, :not_following) unless target_account.nil? || following?
  end

  # Runs inside the save transaction: locking the owner's row keeps two
  # concurrent additions from both passing the count
  def validate_limit
    return if account_id.nil?

    Account.where(id: account_id).lock.pick(:id)
    errors.add(:base, :limit_reached) if self.class.where(account_id: account_id, list_type: list_type).count >= MAX_ENTRIES
  end

  def leave_close_friends
    self.class.where(account_id: account_id, target_account_id: target_account_id, list_type: :close_friends).delete_all
  end
end
