# frozen_string_literal: true

# == Schema Information
#
# Table name: local_event_creation_blocks
#
#  id                    :bigint(8)        not null, primary key
#  reason                :text             default(""), not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  account_id            :bigint(8)        not null
#  created_by_account_id :bigint(8)
#

# Furstodon: a moderator barred this account from creating local events.
# Events it already created are not touched.
class LocalEventCreationBlock < ApplicationRecord
  REASON_LENGTH_LIMIT = 1_000

  belongs_to :account
  belongs_to :created_by_account, class_name: 'Account', optional: true

  normalizes :reason, with: ->(value) { value.strip }

  validates :account_id, uniqueness: true
  validates :reason, length: { maximum: REASON_LENGTH_LIMIT }
end
