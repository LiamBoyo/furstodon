# frozen_string_literal: true

# == Schema Information
#
# Table name: story_reports
#
#  id         :bigint(8)        not null, primary key
#  created_at :datetime         not null
#  report_id  :bigint(8)        not null
#  story_id   :bigint(8)        not null
#

# Furstodon: links a moderation report to the story it is about, like
# CollectionReport does for collections.
class StoryReport < ApplicationRecord
  belongs_to :report
  belongs_to :story, inverse_of: :story_reports

  validates :story_id, uniqueness: { scope: :report_id }
end
