# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::LocalEvents::Participations' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with local events enabled'

  let(:event) { Fabricate(:local_event) }

  describe 'POST /api/v1/local_events/:slug/participation' do
    it 'marks interest, then switches to going without counting twice' do
      post "/api/v1/local_events/#{event.slug}/participation", headers: headers, params: { status: 'interested' }

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to include(participation: 'interested', interested_count: 1, going_count: 0, participants_count: 1)

      post "/api/v1/local_events/#{event.slug}/participation", headers: headers, params: { status: 'going' }

      expect(response.parsed_body).to include(participation: 'going', interested_count: 0, going_count: 1, participants_count: 1)
      expect(event.participations.count).to eq 1
    end

    it 'rejects unknown statuses' do
      post "/api/v1/local_events/#{event.slug}/participation", headers: headers, params: { status: 'maybe' }

      expect(response).to have_http_status(422)
      expect(event.participations.reload).to be_empty
    end

    it 'answers 404 for a private event the user is not invited to' do
      private_event = Fabricate(:local_event, visibility: 'private')

      post "/api/v1/local_events/#{private_event.slug}/participation", headers: headers, params: { status: 'going' }

      expect(response).to have_http_status(404)
      expect(private_event.participations.reload).to be_empty
    end

    it 'lets an invited account participate in a private event' do
      private_event = Fabricate(:local_event, visibility: 'private')
      Fabricate(:local_event_invitation, local_event: private_event, account: user.account)

      post "/api/v1/local_events/#{private_event.slug}/participation", headers: headers, params: { status: 'going' }

      expect(response).to have_http_status(200)
    end

    it 'is forbidden once the event is over' do
      past_event = Fabricate(:local_event, starts_at: 3.hours.ago, ends_at: 1.hour.ago)

      post "/api/v1/local_events/#{past_event.slug}/participation", headers: headers, params: { status: 'going' }

      expect(response).to have_http_status(403)
    end

    it 'does not federate anything' do
      expect { post "/api/v1/local_events/#{event.slug}/participation", headers: headers, params: { status: 'going' } }
        .to not_change { ActivityPub::DeliveryWorker.jobs.size }
        .and(not_change { ActivityPub::LowPriorityDeliveryWorker.jobs.size })
    end
  end

  describe 'DELETE /api/v1/local_events/:slug/participation' do
    it 'removes the mark' do
      Fabricate(:local_event_participation, local_event: event, account: user.account)

      delete "/api/v1/local_events/#{event.slug}/participation", headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to include(participation: nil, participants_count: 0)
      expect(event.participations.reload).to be_empty
    end
  end
end
