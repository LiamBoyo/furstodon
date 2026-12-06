# frozen_string_literal: true

# == Schema Information
#
# Table name: local_event_invitations
#
#  id                    :bigint(8)        not null, primary key
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  account_id            :bigint(8)        not null
#  invited_by_account_id :bigint(8)
#  local_event_id        :bigint(8)        not null
#

# Furstodon: an account invited to a private local event. Invited accounts
# count as approved: they can see the event and mark participation.
class LocalEventInvitation < ApplicationRecord
  belongs_to :local_event, inverse_of: :invitations
  belongs_to :account
  belongs_to :invited_by_account, class_name: 'Account', optional: true

  validates :account_id, uniqueness: { scope: :local_event_id }
  validate :account_is_local, on: :create
  validate :account_is_not_organizer, on: :create

  private

  def account_is_local
    errors.add(:account, :invalid) if account.present? && !account.local?
  end

  def account_is_not_organizer
    errors.add(:account, :invalid) if account.present? && local_event.present? && account.id == local_event.account_id
  end
end
