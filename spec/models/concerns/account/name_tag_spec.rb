# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Account::NameTag do
  let(:account) { Fabricate(:account) }

  describe '.event_name_tag_text' do
    it 'uses the short tag of a public event' do
      event = Fabricate.build(:local_event, title: 'Midwest FurFest 2026', short_tag: 'MFF')

      expect(Account.event_name_tag_text(event)).to eq 'MFF'
    end

    it 'falls back to the shortened title of a public event' do
      event = Fabricate.build(:local_event, title: 'Midwest FurFest 2026', short_tag: nil)

      expect(Account.event_name_tag_text(event)).to eq 'Midwest Fur…'
    end

    it 'keeps a short public title as it is' do
      event = Fabricate.build(:local_event, title: 'Furmeet', short_tag: nil)

      expect(Account.event_name_tag_text(event)).to eq 'Furmeet'
    end

    it 'uses the short tag the organizer chose for a private event' do
      event = Fabricate.build(:local_event, title: 'Secret birthday party', short_tag: 'Bday', visibility: 'private')

      expect(Account.event_name_tag_text(event)).to eq 'Bday'
    end

    it 'never puts the title of a private event in a tag' do
      event = Fabricate.build(:local_event, title: 'Secret', short_tag: nil, visibility: 'private')

      expect(Account.event_name_tag_text(event)).to be_nil
      expect(Account.event_name_tag_attributes(event)).to be_nil
    end

    it 'does not split an emoji when shortening a title' do
      family = "\u{1F469}\u200D\u{1F469}\u200D\u{1F467}"
      event = Fabricate.build(:local_event, title: "Party #{family}#{family}", short_tag: nil)

      expect(Account.event_name_tag_text(event)).to eq "Party #{family}…"

      event.title = "Partyy #{family}!"
      expect(Account.event_name_tag_text(event)).to eq 'Partyy…'
    end
  end

  describe '.event_name_tag_attributes' do
    it 'links a public event and expires one day after it ends' do
      event = Fabricate(:local_event, short_tag: 'MFF', starts_at: 2.days.from_now, ends_at: 4.days.from_now)

      expect(Account.event_name_tag_attributes(event)).to eq(
        name_tag_text: 'MFF',
        name_tag_local_event_id: event.id,
        name_tag_event_slug: event.slug,
        name_tag_expires_at: event.ends_at + 1.day
      )
    end

    it 'expires one day after the start of an event without an end' do
      event = Fabricate(:local_event, starts_at: 2.days.from_now)

      expect(Account.event_name_tag_attributes(event)[:name_tag_expires_at]).to eq event.starts_at + 1.day
    end

    it 'does not link a private event' do
      event = Fabricate(:local_event, short_tag: 'Bday', visibility: 'private')

      expect(Account.event_name_tag_attributes(event)).to include(name_tag_text: 'Bday', name_tag_event_slug: nil)
    end

    it 'gives nothing for a hidden event' do
      event = Fabricate(:local_event, short_tag: 'MFF', hidden_at: Time.now.utc)

      expect(Account.event_name_tag_attributes(event)).to be_nil
    end
  end

  describe '#name_tag_active?' do
    it 'is active without an expiry and until the expiry' do
      account.set_custom_name_tag!('Hi')
      expect(account.name_tag_active?).to be true

      account.set_custom_name_tag!('Hi', expires_at: 1.hour.from_now)
      expect(account.name_tag_active?).to be true
      expect(account.name_tag_active?(2.hours.from_now)).to be false
    end

    it 'is inactive without a tag' do
      expect(account.name_tag_active?).to be false
    end
  end

  describe '#set_custom_name_tag!' do
    it 'replaces an event tag and never links' do
      event = Fabricate(:local_event, short_tag: 'MFF')
      account.set_event_name_tag!(event)

      account.set_custom_name_tag!('Custom')

      expect(account.reload).to have_attributes(name_tag_text: 'Custom', name_tag_local_event_id: nil, name_tag_event_slug: nil, name_tag_source: :custom)
    end
  end

  describe 'keeping event tags in line with the event' do
    let(:event) { Fabricate(:local_event, title: 'Midwest FurFest', short_tag: 'MFF', starts_at: 2.days.from_now, ends_at: 4.days.from_now) }
    let(:other) { Fabricate(:account) }

    before do
      account.set_event_name_tag!(event)
      other.set_custom_name_tag!('Custom')
    end

    it 'follows a new short tag' do
      event.update!(short_tag: 'MWFF')

      expect(account.reload.name_tag_text).to eq 'MWFF'
      expect(other.reload.name_tag_text).to eq 'Custom'
    end

    it 'follows a new title when the public event has no short tag' do
      event.update!(short_tag: nil)
      expect(account.reload.name_tag_text).to eq 'Midwest Fur…'

      event.update!(title: 'Furmeet')
      expect(account.reload.name_tag_text).to eq 'Furmeet'
    end

    it 'follows new times' do
      new_end = 10.days.from_now
      event.update!(ends_at: new_end)

      expect(account.reload.name_tag_expires_at).to be_within(1.second).of(new_end + 1.day)
    end

    it 'drops the link but keeps the short tag when the event becomes private' do
      event.update!(visibility: 'private')

      expect(account.reload).to have_attributes(name_tag_text: 'MFF', name_tag_event_slug: nil, name_tag_local_event_id: event.id)
    end

    it 'removes the tag rather than show the title when a private event loses its short tag' do
      event.update!(visibility: 'private')
      event.update!(short_tag: nil)

      expect(account.reload.name_tag_text).to be_nil
      expect(account.name_tag_local_event_id).to be_nil
    end

    it 'removes the tag when a public event without short tag becomes private' do
      event.update!(short_tag: nil)
      event.update!(visibility: 'private')

      expect(account.reload.name_tag_text).to be_nil
    end

    it 'removes the tag when the event is hidden' do
      event.update_attribute(:hidden_at, Time.now.utc)

      expect(account.reload.name_tag_text).to be_nil
      expect(other.reload.name_tag_text).to eq 'Custom'
    end

    it 'removes the tag when the event is deleted' do
      event.destroy!

      expect(account.reload.name_tag_text).to be_nil
      expect(other.reload.name_tag_text).to eq 'Custom'
    end

    it 'leaves the tags alone on unrelated changes' do
      expect { event.update!(location: 'Chicago') }.to_not(change { account.reload.attributes.slice('name_tag_text', 'name_tag_expires_at') })
    end
  end
end
