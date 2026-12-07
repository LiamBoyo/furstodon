# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::LocalEvents::Participants' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with local events enabled'

  describe 'GET /api/v1/local_events/:slug/participants' do
    it 'lists participants with their status, without suspended accounts' do
      event = Fabricate(:local_event)
      interested = Fabricate(:local_event_participation, local_event: event, status: 'interested')
      Fabricate(:local_event_participation, local_event: event, status: 'going').account.suspend!

      get "/api/v1/local_events/#{event.slug}/participants", headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body.size).to eq 1
      expect(response.parsed_body.first).to include(status: 'interested')
      expect(response.parsed_body.first[:account]).to include(id: interested.account_id.to_s)
    end

    it 'leaves out accounts that hide their events, but keeps them in the counts' do
      event = Fabricate(:local_event)
      shown = Fabricate(:local_event_participation, local_event: event)
      hidden = Fabricate(:local_event_participation, local_event: event, status: 'going')
      hidden.account.update!(show_local_events: false)

      get "/api/v1/local_events/#{event.slug}/participants", headers: headers

      expect(response.parsed_body.map { |participant| participant[:account][:id] }).to eq [shown.account_id.to_s]

      get "/api/v1/local_events/#{event.slug}", headers: headers

      expect(response.parsed_body).to include(interested_count: 1, going_count: 1, participants_count: 2)
    end

    it 'still lists the current user when they hide their events' do
      event = Fabricate(:local_event)
      Fabricate(:local_event_participation, local_event: event, account: user.account)
      user.account.update!(show_local_events: false)

      get "/api/v1/local_events/#{event.slug}/participants", headers: headers

      expect(response.parsed_body.map { |participant| participant[:account][:id] }).to eq [user.account_id.to_s]
    end

    it 'answers 404 for a private event the user is not invited to' do
      event = Fabricate(:local_event, visibility: 'private')

      get "/api/v1/local_events/#{event.slug}/participants", headers: headers

      expect(response).to have_http_status(404)
    end
  end
end
