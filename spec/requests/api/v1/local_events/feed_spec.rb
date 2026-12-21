# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'GET /api/v1/local_events?scope=feed' do
  include_context 'with API authentication', oauth_scopes: 'read'
  include_context 'with local events enabled'

  let(:viewer) { user.account }

  def attend(event, *statuses)
    statuses.each do |status|
      account = Fabricate(:account)
      viewer.follow!(account)
      Fabricate(:local_event_participation, local_event: event, account: account, status: status)
    end
  end

  def feed(**params)
    get '/api/v1/local_events', params: { scope: 'feed', **params }, headers: headers
    expect(response).to have_http_status(200)
    response.parsed_body.pluck(:slug)
  end

  it 'puts events with followed participants first, going counting twice, then the earliest' do
    soon = Fabricate(:local_event, title: 'Soon', starts_at: 1.day.from_now)
    later = Fabricate(:local_event, title: 'Later', starts_at: 3.weeks.from_now)
    one_going = Fabricate(:local_event, title: 'One going', starts_at: 2.weeks.from_now)
    two_interested = Fabricate(:local_event, title: 'Two interested', starts_at: 1.week.from_now)
    three_interested = Fabricate(:local_event, title: 'Three interested', starts_at: 4.weeks.from_now)
    attend(one_going, 'going')
    attend(two_interested, 'interested', 'interested')
    attend(three_interested, 'interested', 'interested', 'interested')

    # three_interested (3) > two_interested (2) = one_going (2, but later) > soon > later
    expect(feed).to eq [three_interested, two_interested, one_going, soon, later].map(&:slug)
  end

  it 'gives at most six events, even when asked for more' do
    Fabricate.times(8, :local_event)

    expect(feed(limit: 40).size).to eq 6
  end

  it 'leaves out private, hidden, past and blocking organizers’ events' do
    listed = Fabricate(:local_event)
    Fabricate(:local_event, visibility: 'private')
    Fabricate(:local_event, hidden_at: Time.now.utc)
    Fabricate(:local_event, starts_at: 2.days.ago)
    Fabricate(:local_event).account.block!(viewer)

    expect(feed).to eq [listed.slug]
  end

  it 'does not rank by participants the viewer cannot see' do
    plain = Fabricate(:local_event, starts_at: 1.day.from_now)
    muted = Fabricate(:local_event, starts_at: 2.days.from_now)
    attend(muted, 'going')
    viewer.mute!(muted.participations.first.account)

    expect(feed).to eq [plain.slug, muted.slug]
  end

  it 'includes followed_attending' do
    event = Fabricate(:local_event)
    attend(event, 'going')

    get '/api/v1/local_events', params: { scope: 'feed' }, headers: headers

    expect(response.parsed_body.first[:followed_attending]).to include(going_count: 1)
  end

  it 'is empty without upcoming public events' do
    expect(feed).to eq []
  end
end
