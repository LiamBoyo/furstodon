# frozen_string_literal: true

require 'rails_helper'

RSpec.describe REST::AccountSerializer, '#commission' do
  subject { serialize(account) }

  include_context 'with commissions enabled'

  def serialize(record, serializer = described_class)
    serialized_record_json(record, serializer, options: { scope: nil, scope_name: :current_user })
  end

  let(:account) { Fabricate(:account) }

  it 'exposes an open status with its note and link' do
    account.set_commission!(status: 'open', note: 'Sketches', url: 'https://example.com/tos')

    expect(subject['commission']).to eq('status' => 'open', 'note' => 'Sketches', 'url' => 'https://example.com/tos')
  end

  it 'exposes a closed status without note or link' do
    account.set_commission!(status: 'closed', note: nil, url: nil)

    expect(subject['commission']).to eq('status' => 'closed', 'note' => nil, 'url' => nil)
  end

  it 'leaves out a hidden status, even with a stored note' do
    account.set_commission!(status: nil, note: 'Back in spring', url: nil)

    expect(subject).to_not have_key('commission')
  end

  it 'never exposes a link that is not http(s)' do
    account.update_columns(commission_status: 'open', commission_url: 'javascript:alert(1)')

    expect(subject['commission']['url']).to be_nil
  end

  it 'leaves out the status of a suspended account' do
    account.set_commission!(status: 'open', note: nil, url: nil)
    account.suspend!

    expect(subject).to_not have_key('commission')
  end

  it 'leaves out the status of a remote account' do
    remote = Fabricate(:account, domain: 'example.com', commission_status: 'open')

    expect(serialize(remote)).to_not have_key('commission')
  end

  context 'when commissions are switched off' do
    include_context 'with commissions enabled', mode: 'false'

    it 'leaves out the status' do
      account.set_commission!(status: 'open', note: nil, url: nil)

      expect(subject).to_not have_key('commission')
    end
  end

  context 'when commissions are for admins only' do
    include_context 'with commissions enabled', mode: 'admins'

    it 'still shows a status to every reader' do
      account.set_commission!(status: 'open', note: nil, url: nil)

      expect(subject['commission']).to include('status' => 'open')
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

    it 'serializes statuses of accounts with a commission status with no more queries than without' do
      # Warm up per-process caches (settings, emojis…) so both runs compare fairly
      serialize_statuses.call

      without_status = query_count(&serialize_statuses)

      accounts.each { |a| a.set_commission!(status: 'open', note: 'Sketches', url: 'https://example.com') }
      with_status = query_count(&serialize_statuses)

      expect(with_status).to eq without_status
      expect(serialize(Status.where(account: accounts.first).first, REST::StatusSerializer).dig('account', 'commission', 'status')).to eq 'open'
    end
  end
end
