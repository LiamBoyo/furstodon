# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LocalEventPolicy do
  let(:policy) { described_class }
  let(:organizer) { Fabricate(:user).account }
  let(:stranger) { Fabricate(:user).account }
  let(:invitee) { Fabricate(:user).account }
  let(:moderator) { Fabricate(:moderator_user).account }

  let(:public_event) { Fabricate(:local_event, account: organizer) }
  let(:private_event) do
    Fabricate(:local_event, account: organizer, visibility: 'private').tap do |event|
      Fabricate(:local_event_invitation, local_event: event, account: invitee)
    end
  end

  permissions :index? do
    it 'permits signed-in users only' do
      expect(policy).to permit(stranger, LocalEvent)
      expect(policy).to_not permit(nil, LocalEvent)
    end
  end

  permissions :show? do
    it 'shows a public event to everyone, logged out included' do
      expect(policy).to permit(nil, public_event)
      expect(policy).to permit(stranger, public_event)
      expect(policy).to permit(organizer, public_event)
    end

    it 'shows a private event to the organizer and invited accounts only' do
      expect(policy).to permit(organizer, private_event)
      expect(policy).to permit(invitee, private_event)
      expect(policy).to_not permit(stranger, private_event)
      expect(policy).to_not permit(nil, private_event)
      expect(policy).to_not permit(moderator, private_event)
    end

    it 'shows a hidden public event to the organizer and moderators only' do
      public_event.update!(hidden_at: Time.now.utc)

      expect(policy).to permit(organizer, public_event)
      expect(policy).to permit(moderator, public_event)
      expect(policy).to_not permit(stranger, public_event)
      expect(policy).to_not permit(nil, public_event)
    end

    it 'hides a hidden private event from invited accounts' do
      private_event.update!(hidden_at: Time.now.utc)

      expect(policy).to permit(organizer, private_event)
      expect(policy).to_not permit(invitee, private_event)
    end

    it 'hides events from accounts the organizer blocks' do
      organizer.block!(stranger)
      organizer.block!(invitee)

      expect(policy).to_not permit(stranger, public_event)
      expect(policy).to_not permit(invitee, private_event)
    end

    it 'hides every event of a suspended organizer' do
      public_event
      organizer.suspend!

      expect(policy).to_not permit(stranger, public_event)
      expect(policy).to_not permit(organizer, public_event)
    end
  end

  permissions :create? do
    it 'permits local signed-in users' do
      expect(policy).to permit(stranger, LocalEvent)
      expect(policy).to_not permit(nil, LocalEvent)
    end

    it 'denies accounts barred from creating events' do
      Fabricate(:local_event_creation_block, account: stranger)

      expect(policy).to_not permit(stranger, LocalEvent)
    end

    it 'denies limited and suspended accounts' do
      silenced = Fabricate(:user).account.tap(&:silence!)
      suspended = Fabricate(:user).account.tap(&:suspend!)

      expect(policy).to_not permit(silenced, LocalEvent)
      expect(policy).to_not permit(suspended, LocalEvent)
    end
  end

  permissions :update?, :destroy? do
    it 'permits the organizer only' do
      expect(policy).to permit(organizer, public_event)
      expect(policy).to_not permit(stranger, public_event)
      expect(policy).to_not permit(moderator, public_event)
      expect(policy).to_not permit(nil, public_event)
    end
  end

  permissions :participate? do
    it 'permits whoever can see the event while it has not ended' do
      expect(policy).to permit(stranger, public_event)
      expect(policy).to permit(invitee, private_event)
      expect(policy).to_not permit(stranger, private_event)
      expect(policy).to_not permit(nil, public_event)
    end

    it 'denies once the event is over' do
      past_event = Fabricate(:local_event, account: organizer, starts_at: 3.hours.ago, ends_at: 1.hour.ago)

      expect(policy).to_not permit(stranger, past_event)
    end
  end

  permissions :manage_invitations? do
    it 'permits the organizer of a private event only' do
      expect(policy).to permit(organizer, private_event)
      expect(policy).to_not permit(invitee, private_event)
      expect(policy).to_not permit(organizer, public_event)
    end
  end
end
