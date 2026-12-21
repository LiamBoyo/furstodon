# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::LocalEvents::FollowedParticipants' do
  include_context 'with API authentication', oauth_scopes: 'read'
  include_context 'with local events enabled'

  let(:viewer) { user.account }
  let(:event) { Fabricate(:local_event) }

  def attend(status, follow: true)
    account = Fabricate(:account)
    viewer.follow!(account) if follow
    Fabricate(:local_event_participation, local_event: event, account: account, status: status)
    account
  end

  describe 'GET /api/v1/local_events/:slug/followed_participants' do
    it 'lists the followed participants with their status, going first' do
      interested = attend('interested')
      going = attend('going')
      attend('going', follow: false)
      viewer.mute!(attend('going'))

      get "/api/v1/local_events/#{event.slug}/followed_participants", headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body.map { |p| [p[:status], p.dig(:account, :id)] })
        .to eq [['going', going.id.to_s], ['interested', interested.id.to_s]]
    end

    it 'answers 404 for a private event the user is not invited to' do
      private_event = Fabricate(:local_event, visibility: 'private')

      get "/api/v1/local_events/#{private_event.slug}/followed_participants", headers: headers

      expect(response).to have_http_status(404)
    end

    it 'requires a signed-in user' do
      get "/api/v1/local_events/#{event.slug}/followed_participants"

      expect(response).to have_http_status(401)
    end

    context 'when local events are switched off' do
      include_context 'with local events enabled', mode: 'false'

      it 'answers 404' do
        get "/api/v1/local_events/#{event.slug}/followed_participants", headers: headers

        expect(response).to have_http_status(404)
      end
    end
  end
end
