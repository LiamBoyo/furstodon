# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LocalEventParticipation do
  it 'allows one row per account and event' do
    participation = Fabricate(:local_event_participation)
    duplicate = Fabricate.build(:local_event_participation, local_event: participation.local_event, account: participation.account, status: 'going')

    expect(duplicate).to_not be_valid
  end

  it 'switches between interested and going without counting twice' do
    participation = Fabricate(:local_event_participation, status: 'interested')
    participation.update!(status: 'going')

    expect(LocalEvent.participant_counts([participation.local_event])[participation.local_event_id]).to eq('interested' => 0, 'going' => 1)
  end

  it 'rejects unknown statuses' do
    expect(Fabricate.build(:local_event_participation, status: 'maybe')).to_not be_valid
  end

  it 'rejects remote accounts' do
    expect(Fabricate.build(:local_event_participation, account: Fabricate(:account, domain: 'example.com'))).to_not be_valid
  end
end
