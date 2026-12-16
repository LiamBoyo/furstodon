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
