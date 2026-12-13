# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StoryReport do
  let(:story) { Fabricate(:story) }
  let(:report) { Fabricate(:report, target_account: story.account) }

  it 'links a report to a story once' do
    described_class.create!(report: report, story: story)

    expect(report.story_reports.map(&:story)).to eq [story]
    expect(story.reports).to eq [report]
    expect(described_class.new(report: report, story: story)).to_not be_valid
  end

  it 'keeps the story when the report is deleted' do
    described_class.create!(report: report, story: story)

    expect { report.destroy! }.to change(described_class, :count).by(-1)
    expect(story.reload).to be_present
  end

  it 'does not let a reported story be deleted from under its report' do
    described_class.create!(report: report, story: story)

    expect { story.delete }.to raise_error(ActiveRecord::InvalidForeignKey)
  end
end
