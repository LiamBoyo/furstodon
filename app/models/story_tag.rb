# frozen_string_literal: true

# == Schema Information
#
# Table name: story_tags
#
#  id         :bigint(8)        not null, primary key
#  created_at :datetime         not null
#  account_id :bigint(8)        not null
#  story_id   :bigint(8)        not null
#

# Furstodon: an account tagged (mentioned) in a story. A tag never grants
# visibility: only accounts that Story.visible_to already lets see the story
# can be tagged, and the author must not mute them either (blocks both ways
# are part of visible_to). The tagged account can remove itself. Not a
# Mention, never federated.
class StoryTag < ApplicationRecord
  belongs_to :story, inverse_of: :tags
  belongs_to :account

  validates :account_id, uniqueness: { scope: :story_id }
  validate :validate_limit, on: :create
  validate :validate_allowed, on: :create

  private

  def validate_limit
    return if story.nil?

    errors.add(:base, :limit_reached) if self.class.where(story_id: story_id).count >= Story::MAX_TAGS
  end

  def validate_allowed
    return if story.nil? || account.nil?

    errors.add(:account, :invalid) unless story.persisted? && story.visible_to?(account) && !story.account.muting?(account)
  end
end
