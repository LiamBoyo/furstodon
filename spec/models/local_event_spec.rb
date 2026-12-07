# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LocalEvent do
  describe 'slug generation' do
    it 'transliterates Hungarian accents' do
      event = Fabricate(:local_event, title: 'Őszi találkozó és ünnep')

      expect(event.slug).to eq 'oszi-talalkozo-es-unnep'
    end

    it 'adds a numeric suffix on collision' do
      first = Fabricate(:local_event, title: 'Furmeet')
      second = Fabricate(:local_event, title: 'Furmeet')
      third = Fabricate(:local_event, title: 'Furmeet!')

      expect([first.slug, second.slug, third.slug]).to eq %w(furmeet furmeet-2 furmeet-3)
    end

    it 'avoids reserved words' do
      expect(Fabricate(:local_event, title: 'New').slug).to eq 'new-event'
      expect(Fabricate(:local_event, title: 'Edit').slug).to eq 'edit-event'
    end

    it 'falls back when nothing usable is left' do
      expect(Fabricate(:local_event, title: '🎉🎉').slug).to eq 'event'
    end

    it 'caps the length' do
      event = Fabricate(:local_event, title: 'a' * 100)

      expect(event.slug.length).to eq described_class::SLUG_LENGTH_LIMIT
    end

    it 'keeps the slug when the title changes' do
      event = Fabricate(:local_event, title: 'Furmeet')
      event.update!(title: 'Something else')

      expect(event.reload.slug).to eq 'furmeet'
    end
  end

  describe 'validations' do
    it 'requires a title and a start' do
      event = described_class.new(account: Fabricate(:account))

      expect(event).to_not be_valid
      expect(event.errors).to include(:title, :starts_at)
    end

    it 'rejects an end before the start' do
      event = Fabricate.build(:local_event, starts_at: 2.days.from_now, ends_at: 1.day.from_now)

      expect(event).to_not be_valid
      expect(event.errors.details[:ends_at]).to include(error: :before_start)
    end

    it 'only accepts http(s) links' do
      expect(Fabricate.build(:local_event, url: 'https://example.com/meet')).to be_valid
      expect(Fabricate.build(:local_event, url: 'javascript:alert(1)')).to_not be_valid
      expect(Fabricate.build(:local_event, url: '  ')).to be_valid
    end

    it 'rejects javascript: and data: links' do
      [
        'javascript:alert(1)',
        'JavaScript:alert(1)',
        '  javascript:alert(1)',
        'javascript://example.com/%0Aalert(1)',
        'data:text/html,<script>alert(1)</script>',
        'data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==',
      ].each do |url|
        event = Fabricate.build(:local_event, url: url)

        expect(event).to_not be_valid, "expected #{url.inspect} to be rejected"
        expect(event.errors.details[:url]).to include(error: :invalid)
      end
    end

    it 'rejects unknown visibilities' do
      expect(Fabricate.build(:local_event, visibility: 'unlisted')).to_not be_valid
    end

    it 'rejects remote organizers' do
      event = Fabricate.build(:local_event, account: Fabricate(:account, domain: 'example.com'))

      expect(event).to_not be_valid
      expect(event.errors).to include(:account)
    end

    it 'limits upcoming events per organizer' do
      stub_const('LocalEvent::UPCOMING_PER_ACCOUNT_LIMIT', 2)
      account = Fabricate(:account)
      Fabricate(:local_event, account: account, starts_at: 2.days.ago)
      Fabricate.times(2, :local_event, account: account)

      expect(Fabricate.build(:local_event, account: account)).to_not be_valid
    end
  end

  describe 'short tag' do
    def short_tag_for(value)
      Fabricate.build(:local_event, short_tag: value).short_tag
    end

    it 'collapses whitespace and line breaks and trims the ends' do
      expect(short_tag_for("  MFF \n\t 2026  ")).to eq 'MFF 2026'
    end

    it 'removes control and bidirectional formatting characters' do
      expect(short_tag_for("M\u0000F\u0007F")).to eq 'M F F'
      expect(short_tag_for("\u202EFFM\u202C")).to eq 'FFM'
      expect(short_tag_for("MFF\u2066x\u2069")).to eq 'MFF x'
    end

    it 'removes the name tag prefix' do
      expect(short_tag_for("\u{1F51C} MFF")).to eq 'MFF'
      expect(short_tag_for("MFF\u{1F51C}")).to eq 'MFF'
    end

    it 'keeps other emoji and accented letters' do
      expect(short_tag_for('🐾 Őszi')).to eq '🐾 Őszi'
    end

    it 'is nil when blank or left out' do
      expect(short_tag_for(" \n\u{1F51C} ")).to be_nil
      expect(short_tag_for(nil)).to be_nil
      expect(Fabricate(:local_event).short_tag).to be_nil
    end

    it 'allows at most twelve characters after normalizing' do
      expect(Fabricate.build(:local_event, short_tag: 'A' * 12)).to be_valid
      expect(Fabricate.build(:local_event, short_tag: "  #{'A' * 12}  ")).to be_valid

      event = Fabricate.build(:local_event, short_tag: 'A' * 13)
      expect(event).to_not be_valid
      expect(event.errors[:short_tag]).to be_present
    end
  end

  describe '.upcoming' do
    it 'includes future and ongoing events, but not finished ones' do
      future = Fabricate(:local_event, starts_at: 1.day.from_now)
      ongoing = Fabricate(:local_event, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
      finished = Fabricate(:local_event, starts_at: 3.hours.ago, ends_at: 1.hour.ago)
      started = Fabricate(:local_event, starts_at: 1.hour.ago)

      expect(described_class.upcoming).to include(future, ongoing)
      expect(described_class.upcoming).to_not include(finished, started)
    end
  end

  describe '.listed_publicly' do
    it 'excludes private and hidden events and suspended organizers' do
      listed = Fabricate(:local_event)
      private_event = Fabricate(:local_event, visibility: 'private')
      hidden = Fabricate(:local_event, hidden_at: Time.now.utc)
      suspended = Fabricate(:local_event)
      suspended.account.suspend!

      expect(described_class.listed_publicly).to contain_exactly(listed)
      expect(described_class.listed_publicly).to_not include(private_event, hidden, suspended)
    end
  end

  describe '.participant_counts' do
    it 'counts interested and going separately, ignoring suspended accounts' do
      event = Fabricate(:local_event)
      other = Fabricate(:local_event)
      Fabricate.times(2, :local_event_participation, local_event: event, status: 'interested')
      Fabricate(:local_event_participation, local_event: event, status: 'going')
      Fabricate(:local_event_participation, local_event: event, status: 'going').account.suspend!

      expect(described_class.participant_counts([event, other])).to eq(
        event.id => { 'interested' => 2, 'going' => 1 },
        other.id => { 'interested' => 0, 'going' => 0 }
      )
    end
  end

  describe '#safe_url' do
    it 'is the URL for http(s) links' do
      expect(Fabricate.build(:local_event, url: 'https://example.com/meet').safe_url).to eq 'https://example.com/meet'
      expect(Fabricate.build(:local_event, url: 'http://example.com/meet').safe_url).to eq 'http://example.com/meet'
    end

    it 'is nil without a URL' do
      expect(Fabricate.build(:local_event, url: nil).safe_url).to be_nil
    end

    it 'is nil for other schemes, even when stored without validation' do
      event = Fabricate(:local_event)

      %w(javascript:alert(1) data:text/html,hi ftp://example.com/file).each do |url|
        event.update_column(:url, url)

        expect(event.reload.safe_url).to be_nil
      end
    end
  end

  describe '#to_log_human_identifier' do
    it 'is the title' do
      expect(Fabricate.build(:local_event, title: 'Furmeet').to_log_human_identifier).to eq 'Furmeet'
    end
  end

  describe 'account deletion' do
    it 'purges the events, participations and invitations of a deleted account' do
      account = Fabricate(:user).account
      event = Fabricate(:local_event, account: account)
      Fabricate(:local_event_participation, local_event: event)
      Fabricate(:local_event_participation, account: account)
      Fabricate(:local_event_invitation, account: account)

      DeleteAccountService.new.call(account, reserve_email: false)

      expect(described_class.where(id: event.id)).to_not exist
      expect(LocalEventParticipation.where(local_event_id: event.id)).to_not exist
      expect(LocalEventParticipation.where(account: account)).to_not exist
      expect(LocalEventInvitation.where(account: account)).to_not exist
    end
  end
end
