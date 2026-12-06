# frozen_string_literal: true

# == Schema Information
#
# Table name: local_event_participations
#
#  id             :bigint(8)        not null, primary key
#  status         :integer          default("interested"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  account_id     :bigint(8)        not null
#  local_event_id :bigint(8)        not null
#

# Furstodon: an account marked a local event as "interested" or "going".
# One row per account and event, so switching between the two never counts twice.
class LocalEventParticipation < ApplicationRecord
  belongs_to :local_event, inverse_of: :participations
  belongs_to :account

  enum :status, { interested: 0, going: 1 }, validate: true

  validates :account_id, uniqueness: { scope: :local_event_id }
  validate :account_is_local, on: :create

  private

  def account_is_local
    errors.add(:account, :invalid) if account.present? && !account.local?
  end
end
