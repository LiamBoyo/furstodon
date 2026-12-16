# frozen_string_literal: true

require 'rails_helper'

RSpec.describe InitialStateSerializer do
  # Furstodon: paw favourite flag (FURSTODON_PAW_FAVOURITE_ENABLED)
  subject { serialized_record_json(presenter, described_class) }

  let(:presenter) { InitialStatePresenter.new(settings: {}) }

  it 'sends false to the web UI by default' do
    ClimateControl.modify(FURSTODON_PAW_FAVOURITE_ENABLED: nil) do
      expect(subject['meta']['furstodon_paw_favourite']).to be false
    end
  end

  it 'sends true to the web UI when the switch is on' do
    ClimateControl.modify(FURSTODON_PAW_FAVOURITE_ENABLED: 'true') do
      expect(subject['meta']['furstodon_paw_favourite']).to be true
    end
  end

  # Furstodon: stories flag (FURSTODON_STORIES_ENABLED)
  describe 'stories' do
    let(:user) { Fabricate(:user) }
    let(:presenter) { InitialStatePresenter.new(settings: {}, current_account: user.account) }

    it 'sends only the switch and the upload limit, never lists or stories' do
      StoryAudienceEntry.create!(account: user.account, target_account: Fabricate(:account, username: 'secretly_hidden'), list_type: :hidden)

      ClimateControl.modify(FURSTODON_STORIES_ENABLED: 'true') do
        expect(subject['meta']).to include('furstodon_stories' => true, 'furstodon_stories_max_image_size' => Story::IMAGE_LIMIT)
        expect(subject.to_json).to_not include('secretly_hidden')
      end
    end

    it 'sends false in admins mode to everyone else' do
      ClimateControl.modify(FURSTODON_STORIES_ENABLED: 'admins') do
        expect(subject['meta']['furstodon_stories']).to be false
        expect(subject['meta']).to_not have_key('furstodon_stories_max_image_size')
      end
    end
  end

  # Furstodon: double tap like flag (FURSTODON_DOUBLE_TAP_LIKE_ENABLED)
  it 'sends the double tap like switch to the web UI, off by default' do
    ClimateControl.modify(FURSTODON_DOUBLE_TAP_LIKE_ENABLED: nil) do
      expect(serialized_record_json(presenter, described_class)['meta']['furstodon_double_tap_like']).to be false
    end

    ClimateControl.modify(FURSTODON_DOUBLE_TAP_LIKE_ENABLED: 'true') do
      expect(serialized_record_json(presenter, described_class)['meta']['furstodon_double_tap_like']).to be true
    end
  end
end
