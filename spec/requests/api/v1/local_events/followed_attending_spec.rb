# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'followed_attending in the local events API' do
  include_context 'with API authentication', oauth_scopes: 'read'
  include_context 'with local events enabled'

  let(:viewer) { user.account }

  def attend(event, status)
    account = Fabricate(:account)
    viewer.follow!(account)
    Fabricate(:local_event_participation, local_event: event, account: account, status: status)
    account
  end

  def query_count(&block)
    count = 0
    # Only real database queries: cache hits (UserRole.everyone per account…) are free
    counter = ->(*, payload) { count += 1 unless payload[:cached] || %w(SCHEMA TRANSACTION).include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record', &block)
    count
  end

  it 'is in the upcoming list' do
    event = Fabricate(:local_event)
    going = attend(event, 'going')

    get '/api/v1/local_events', headers: headers

    expect(response).to have_http_status(200)
    expect(response.parsed_body.first[:followed_attending]).to include(
      going_count: 1,
      interested_count: 0,
      accounts: [a_hash_including(status: 'going', account: a_hash_including(id: going.id.to_s))]
    )
  end

  it 'is on the event page' do
    event = Fabricate(:local_event)
    attend(event, 'interested')

    get "/api/v1/local_events/#{event.slug}", headers: headers

    expect(response.parsed_body[:followed_attending]).to include(going_count: 0, interested_count: 1)
  end

  it 'is null on the event page for a signed-out visitor' do
    event = Fabricate(:local_event)
    attend(event, 'going')

    get "/api/v1/local_events/#{event.slug}"

    expect(response.parsed_body).to_not have_key(:followed_attending)
  end

  it 'adds the same number of queries for one event as for five' do
    events = Fabricate.times(5, :local_event, account: Fabricate(:account))
    list = -> { get '/api/v1/local_events', headers: headers }
    list.call # warm up per-process caches

    baseline = query_count(&list)
    attend(events.first, 'going')
    attend(events.first, 'interested')
    one = query_count(&list) - baseline

    events.drop(1).each do |event|
      attend(event, 'going')
      attend(event, 'interested')
    end
    five = query_count(&list) - baseline

    expect(five).to eq one
  end
end
