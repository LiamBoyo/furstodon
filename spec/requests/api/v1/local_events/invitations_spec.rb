# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::LocalEvents::Invitations' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with local events enabled'

  let(:event) { Fabricate(:local_event, account: user.account, visibility: 'private') }
  let(:friend) { Fabricate(:user).account }

  describe 'POST /api/v1/local_events/:slug/invitations' do
    it 'invites a local account, who can then see the event' do
      post "/api/v1/local_events/#{event.slug}/invitations", headers: headers, params: { account_id: friend.id }

      expect(response).to have_http_status(200)
      expect(event.invitations.pluck(:account_id)).to eq [friend.id]
      expect(LocalEventPolicy.new(friend, event)).to be_show
    end

    it 'does not invite remote accounts' do
      remote = Fabricate(:account, domain: 'example.com')

      post "/api/v1/local_events/#{event.slug}/invitations", headers: headers, params: { account_id: remote.id }

      expect(response).to have_http_status(404)
      expect(event.invitations.reload).to be_empty
    end

    it 'is forbidden on public events' do
      public_event = Fabricate(:local_event, account: user.account)

      post "/api/v1/local_events/#{public_event.slug}/invitations", headers: headers, params: { account_id: friend.id }

      expect(response).to have_http_status(403)
    end

    it 'is forbidden for invited accounts' do
      other_event = Fabricate(:local_event, visibility: 'private')
      Fabricate(:local_event_invitation, local_event: other_event, account: user.account)

      post "/api/v1/local_events/#{other_event.slug}/invitations", headers: headers, params: { account_id: friend.id }

      expect(response).to have_http_status(403)
      expect(other_event.invitations.pluck(:account_id)).to eq [user.account_id]
    end
  end

  describe 'GET /api/v1/local_events/:slug/invitations' do
    it 'lists invited accounts for the organizer' do
      Fabricate(:local_event_invitation, local_event: event, account: friend)

      get "/api/v1/local_events/#{event.slug}/invitations", headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body.pluck(:id)).to eq [friend.id.to_s]
    end
  end

  describe 'DELETE /api/v1/local_events/:slug/invitations/:account_id' do
    it 'removes the invitation and the participation that came with it' do
      Fabricate(:local_event_invitation, local_event: event, account: friend)
      Fabricate(:local_event_participation, local_event: event, account: friend, status: 'going')

      delete "/api/v1/local_events/#{event.slug}/invitations/#{friend.id}", headers: headers

      expect(response).to have_http_status(200)
      expect(event.invitations.reload).to be_empty
      expect(event.participations.reload).to be_empty
      expect(LocalEventPolicy.new(friend, event.reload)).to_not be_show
    end

    it 'removes a name tag the account took from the event' do
      event.update!(short_tag: 'Party')
      Fabricate(:local_event_invitation, local_event: event, account: friend)
      Fabricate(:local_event_participation, local_event: event, account: friend)
      friend.set_event_name_tag!(event)

      delete "/api/v1/local_events/#{event.slug}/invitations/#{friend.id}", headers: headers

      expect(friend.reload.name_tag_text).to be_nil
    end
  end
end
