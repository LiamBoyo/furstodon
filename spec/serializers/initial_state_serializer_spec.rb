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
end
