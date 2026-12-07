# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Accounts::LocalEvents' do
  include_context 'with API authentication', oauth_scopes: 'read'
  include_context 'with local events enabled'

  let(:account) { Fabricate(:user).account }
  let(:organizer) { Fabricate(:user).account }

  def participate(event, status = 'interested', who: account)
    Fabricate(:local_event_participation, local_event: event, account: who, status: status)
  end

  def get_events(target = account)
    get "/api/v1/accounts/#{target.id}/local_events", headers: headers
  end

  describe 'GET /api/v1/accounts/:account_id/local_events' do
    it 'lists the upcoming public events the account marked, soonest first, with its own status' do
      later = Fabricate(:local_event, account: organizer, starts_at: 3.days.from_now)
      sooner = Fabricate(:local_event, account: organizer, starts_at: 1.day.from_now)
      participate(later, 'going')
      participate(sooner, 'interested')
      participate(sooner, 'going', who: user.account)
      Fabricate(:local_event, account: organizer) # not marked by the account

      get_events

      expect(response).to have_http_status(200)
      expect(response.parsed_body.pluck(:slug)).to eq [sooner.slug, later.slug]
      expect(response.parsed_body.first).to include(profile_participation: 'interested', participation: 'going', participants_count: 2)
      expect(response.parsed_body.second).to include(profile_participation: 'going', participation: nil)
    end

    it 'never lists private events, not even to an invited viewer' do
      event = Fabricate(:local_event, account: organizer, visibility: 'private')
      Fabricate(:local_event_invitation, local_event: event, account: account)
      Fabricate(:local_event_invitation, local_event: event, account: user.account)
      participate(event)

      get_events

      expect(response.parsed_body).to eq []
    end

    it 'leaves out hidden and past events and events of suspended organizers' do
      participate(Fabricate(:local_event, account: organizer, hidden_at: Time.now.utc))
      participate(Fabricate(:local_event, account: organizer, starts_at: 3.hours.ago, ends_at: 1.hour.ago))
      participate(Fabricate(:local_event, account: Fabricate(:user, account_attributes: { suspended_at: Time.now.utc }).account))

      get_events

      expect(response.parsed_body).to eq []
    end

    it 'shows an event still in progress' do
      event = Fabricate(:local_event, account: organizer, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
      participate(event)

      get_events

      expect(response.parsed_body.pluck(:slug)).to eq [event.slug]
    end

    it 'leaves out events of organizers who block the viewer' do
      participate(Fabricate(:local_event, account: organizer))
      organizer.block!(user.account)

      get_events

      expect(response.parsed_body).to eq []
    end

    it 'is empty when the account turned off showing its events' do
      participate(Fabricate(:local_event, account: organizer))
      account.update!(show_local_events: false)

      get_events

      expect(response.parsed_body).to eq []
    end

    it 'is empty when the account blocks the viewer' do
      participate(Fabricate(:local_event, account: organizer))
      account.block!(user.account)

      get_events

      expect(response.parsed_body).to eq []
    end

    it 'is empty for suspended and remote accounts' do
      remote = Fabricate(:account, domain: 'example.com')
      participate(Fabricate(:local_event, account: organizer))
      account.suspend!

      get_events
      expect(response.parsed_body).to eq []

      get_events(remote)
      expect(response.parsed_body).to eq []
    end

    it 'caps the list' do
      Fabricate.times(Api::V1::Accounts::LocalEventsController::LIMIT + 1, :local_event, account: organizer).each { |event| participate(event) }

      get_events

      expect(response.parsed_body.size).to eq Api::V1::Accounts::LocalEventsController::LIMIT
    end

    it 'requires a signed-in user' do
      get "/api/v1/accounts/#{account.id}/local_events"

      expect(response).to have_http_status(401)
    end

    context 'when FURSTODON_EVENTS_ENABLED is false' do
      include_context 'with local events enabled', mode: 'false'

      it 'answers 404' do
        get_events

        expect(response).to have_http_status(404)
      end
    end
  end
end
