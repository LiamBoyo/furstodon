# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LocalEventFollowedAttending do
  subject(:query) { described_class.new(viewer) }

  let(:viewer) { Fabricate(:account) }
  let(:event) { Fabricate(:local_event) }

  def attend(event, status, account: Fabricate(:account), follow: true)
    viewer.follow!(account) if follow
    Fabricate(:local_event_participation, local_event: event, account: account, status: status)
    account
  end

  describe '#summaries' do
    it 'counts followed accounts that are going or interested, separately' do
      attend(event, 'going')
      attend(event, 'going')
      attend(event, 'interested')
      attend(event, 'going', follow: false)

      summary = query.summaries([event])[event.id]

      expect(summary.going_count).to eq 2
      expect(summary.interested_count).to eq 1
      expect(summary.total_count).to eq 3
    end

    it 'gives up to two samples with their status, going before interested' do
      interested = attend(event, 'interested')
      going = attend(event, 'going')
      attend(event, 'interested')

      samples = query.summaries([event])[event.id].samples

      expect(samples.map { |s| [s.account.id, s.status] }).to eq [[going.id, 'going'], [interested.id, 'interested']]
    end

    it 'leaves out events without followed participants' do
      attend(event, 'going', follow: false)

      expect(query.summaries([event])).to eq({})
    end

    it 'leaves out private and hidden events' do
      private_event = Fabricate(:local_event, visibility: 'private')
      hidden_event = Fabricate(:local_event, hidden_at: Time.now.utc)
      attend(private_event, 'going')
      attend(hidden_event, 'going')

      expect(query.summaries([private_event, hidden_event])).to eq({})
    end

    it 'leaves out blocked, blocking, muted and suspended accounts' do
      viewer.block!(attend(event, 'going'))
      attend(event, 'going').block!(viewer)
      viewer.mute!(attend(event, 'going'))
      attend(event, 'going').suspend!
      kept = attend(event, 'interested')

      summary = query.summaries([event])[event.id]

      expect(summary.total_count).to eq 1
      expect(summary.samples.map { |s| s.account.id }).to eq [kept.id]
    end

    it 'counts accounts again once a mute has expired' do
      muted = attend(event, 'going')
      viewer.mute!(muted, duration: 60)
      Mute.find_by(account: viewer, target_account: muted).update_column(:expires_at, 1.minute.ago)

      expect(query.summaries([event])[event.id].going_count).to eq 1
    end

    it 'leaves out accounts that turned off showing their events' do
      attend(event, 'going').update!(show_local_events: false)

      expect(query.summaries([event])).to eq({})
    end

    it 'answers with nothing for a signed-out viewer' do
      attend(event, 'going')

      expect(described_class.new(nil).summaries([event])).to eq({})
    end

    it 'runs the same number of queries for one event as for ten' do
      events = Fabricate.times(10, :local_event)
      events.each { |e| 3.times { attend(e, 'going') } }

      one = query_count { query.summaries(events.first(1)) }
      ten = query_count { query.summaries(events) }

      expect(ten).to eq one
      expect(ten).to be <= 4 # samples, accounts, account_stat and user preloads
    end
  end

  describe '#participants' do
    it 'lists the followed participants with their status, going first' do
      interested = attend(event, 'interested')
      going = attend(event, 'going')
      attend(event, 'going', follow: false)
      viewer.block!(attend(event, 'going'))

      list = query.participants(event)

      expect(list.map { |p| [p.account_id, p.status] }).to eq [[going.id, 'going'], [interested.id, 'interested']]
    end

    it 'is empty for a private event' do
      private_event = Fabricate(:local_event, visibility: 'private')
      attend(private_event, 'going')

      expect(query.participants(private_event)).to be_empty
    end
  end

  def query_count(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless %w(SCHEMA TRANSACTION).include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record', &block)
    count
  end
end
