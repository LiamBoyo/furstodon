# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::LocalEvents::ProfileSettings' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with local events enabled'

  describe 'GET /api/v1/local_events/profile_settings' do
    it 'shows events on the profile by default' do
      get '/api/v1/local_events/profile_settings', headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to eq('show_on_profile' => true)
    end
  end

  describe 'PATCH /api/v1/local_events/profile_settings' do
    it 'turns the setting off and on without federating' do
      expect { patch '/api/v1/local_events/profile_settings', headers: headers, params: { show_on_profile: false } }
        .to change { user.account.reload.show_local_events }.from(true).to(false)

      expect(response.parsed_body).to eq('show_on_profile' => false)
      expect(ActivityPub::UpdateDistributionWorker).to_not have_enqueued_sidekiq_job

      patch '/api/v1/local_events/profile_settings', headers: headers, params: { show_on_profile: true }

      expect(user.account.reload.show_local_events).to be true
    end

    it 'leaves the setting alone when it is not given' do
      user.account.update!(show_local_events: false)

      patch '/api/v1/local_events/profile_settings', headers: headers, params: {}

      expect(user.account.reload.show_local_events).to be false
    end

    context 'without the write scope' do
      include_context 'with API authentication', oauth_scopes: 'read'

      it 'is forbidden' do
        patch '/api/v1/local_events/profile_settings', headers: headers, params: { show_on_profile: false }

        expect(response).to have_http_status(403)
        expect(user.account.reload.show_local_events).to be true
      end
    end
  end

  context 'when FURSTODON_EVENTS_ENABLED is false' do
    include_context 'with local events enabled', mode: 'false'

    it 'answers 404' do
      get '/api/v1/local_events/profile_settings', headers: headers

      expect(response).to have_http_status(404)
    end
  end
end
