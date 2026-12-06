# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LocalEventInvitation do
  let(:event) { Fabricate(:local_event, visibility: 'private') }

  it 'allows one invitation per account and event' do
    invitation = Fabricate(:local_event_invitation, local_event: event)

    expect(Fabricate.build(:local_event_invitation, local_event: event, account: invitation.account)).to_not be_valid
  end

  it 'rejects inviting the organizer' do
    expect(Fabricate.build(:local_event_invitation, local_event: event, account: event.account)).to_not be_valid
  end

  it 'rejects remote accounts' do
    expect(Fabricate.build(:local_event_invitation, local_event: event, account: Fabricate(:account, domain: 'example.com'))).to_not be_valid
  end
end
