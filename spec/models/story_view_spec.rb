# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StoryView do
  describe '.record!' do
    let(:story) { Fabricate(:story) }
    let(:viewer) { Fabricate(:account) }

    it 'records a view once' do
      described_class.record!(story, viewer)
      described_class.record!(story, viewer)

      expect(described_class.where(story: story, account: viewer).count).to eq 1
    end

    it 'never records the author' do
      described_class.record!(story, story.account)

      expect(described_class.where(story: story).count).to eq 0
    end
  end
end
