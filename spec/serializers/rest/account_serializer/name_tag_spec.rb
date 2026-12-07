# frozen_string_literal: true

require 'rails_helper'

RSpec.describe REST::AccountSerializer, '#name_tag' do
  subject { serialize(account) }

  include_context 'with name tags enabled'

  def serialize(record, serializer = described_class)
    serialized_record_json(record, serializer, options: { scope: nil, scope_name: :current_user })
  end

  let(:account) { Fabricate(:account) }
  let(:event) { Fabricate(:local_event, short_tag: 'MFF') }

  context 'with a tag from a public event' do
    before { account.set_event_name_tag!(event) }

    context 'when everyone can open events' do
      include_context 'with local events enabled'

      it 'exposes the text and the event link' do
        expect(subject['name_tag']).to eq('text' => 'MFF', 'event_slug' => event.slug)
      end
    end

    context 'when events are for admins only' do
      include_context 'with local events enabled', mode: 'admins'

      it 'exposes the text without a link nobody else could open' do
        expect(subject['name_tag']).to eq('text' => 'MFF', 'event_slug' => nil)
      end
    end
  end

  context 'with a tag from a private event' do
    include_context 'with local events enabled'

    let(:event) { Fabricate(:local_event, short_tag: 'Bday', visibility: 'private') }

    before { account.set_event_name_tag!(event) }

    it 'exposes the text only' do
      expect(subject['name_tag']).to eq('text' => 'Bday', 'event_slug' => nil)
    end
  end

  it 'leaves out an expired tag' do
    account.set_custom_name_tag!('Old', expires_at: 1.minute.from_now)

    travel_to(2.minutes.from_now) do
      expect(subject).to_not have_key('name_tag')
    end
  end

  it 'leaves out the tag of a suspended account' do
    account.set_custom_name_tag!('Hi')
    account.suspend!

    expect(subject).to_not have_key('name_tag')
  end

  it 'leaves out the tag of a remote account' do
    remote = Fabricate(:account, domain: 'example.com', name_tag_text: 'Hi')

    expect(serialize(remote)).to_not have_key('name_tag')
  end

  context 'when name tags are switched off' do
    include_context 'with name tags enabled', mode: 'false'

    it 'leaves out the tag' do
      account.set_custom_name_tag!('Hi')

      expect(subject).to_not have_key('name_tag')
    end
  end

  context 'when name tags are for admins only' do
    include_context 'with name tags enabled', mode: 'admins'

    it 'still shows a tag to every reader' do
      account.set_custom_name_tag!('Hi')

      expect(subject['name_tag']).to eq('text' => 'Hi', 'event_slug' => nil)
    end
  end

  describe 'query count' do
    let(:accounts) { Fabricate.times(5, :account) }

    def serialize_statuses
      statuses = Status.where(id: accounts.map { |a| Fabricate(:status, account: a).id }).includes(:account).to_a

      -> { statuses.each { |status| serialize(status, REST::StatusSerializer) } }
    end

    def query_count(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless %w(SCHEMA TRANSACTION).include?(payload[:name]) }
      ActiveSupport::Notifications.subscribed(counter, 'sql.active_record', &block)
      count
    end

    it 'serializes statuses of tagged accounts with no more queries than without tags' do
      # Warm up per-process caches (settings, emojis…) so both runs compare fairly
      serialize_statuses.call

      untagged = serialize_statuses
      without_tags = query_count(&untagged)

      accounts.each { |a| a.set_event_name_tag!(event) }
      tagged = serialize_statuses
      with_tags = query_count(&tagged)

      expect(with_tags).to eq without_tags
      expect(serialize(Status.where(account: accounts.first).first, REST::StatusSerializer).dig('account', 'name_tag', 'text')).to eq 'MFF'
    end
  end
end
