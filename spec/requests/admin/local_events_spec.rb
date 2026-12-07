# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin Local Events' do
  include_context 'with local events enabled'

  let(:event) { Fabricate(:local_event, title: 'Furmeet', visibility: 'private') }

  context 'when signed in as a moderator' do
    before { sign_in Fabricate(:moderator_user) }

    it 'lists events, private ones included' do
      event

      get admin_local_events_path(filter: 'all')

      expect(response).to have_http_status(200)
      expect(response.body).to include('Furmeet')
    end

    it 'shows an event' do
      get admin_local_event_path(event.id)

      expect(response).to have_http_status(200)
      expect(response.body).to include(event.slug)
    end

    it 'shows the short name of an event' do
      event.update!(short_tag: 'MFF')

      get admin_local_event_path(event.id)

      expect(response.body).to include('MFF')
    end

    it 'links http(s) URLs of an event' do
      event.update!(url: 'https://example.com/meet')

      get admin_local_event_path(event.id)

      expect(response.parsed_body.at_css('a[href="https://example.com/meet"]')).to be_present
    end

    it 'shows other URLs as plain text, not as links' do
      event.update_column(:url, 'javascript:alert(1)')

      get admin_local_event_path(event.id)

      expect(response).to have_http_status(200)
      expect(response.parsed_body.at_css('a[href^="javascript:"]')).to be_nil
      expect(response.body).to include('javascript:alert(1)')
    end

    it 'hides and unhides an event and logs both' do
      expect { post hide_admin_local_event_path(event.id) }
        .to change { event.reload.hidden? }.from(false).to(true)
        .and change(Admin::ActionLog.where(action: 'hide', target: event), :count).by(1)
      expect(response).to redirect_to(admin_local_event_path(event.id))

      expect { post unhide_admin_local_event_path(event.id) }
        .to change { event.reload.hidden? }.from(true).to(false)
        .and change(Admin::ActionLog.where(action: 'unhide', target: event), :count).by(1)
    end

    it 'does not log hiding an already hidden event again' do
      event.update!(hidden_at: Time.now.utc)

      expect { post hide_admin_local_event_path(event.id) }
        .to_not change(Admin::ActionLog, :count)
    end

    it 'deletes an event and keeps its title in the audit log' do
      delete admin_local_event_path(event.id)

      expect(response).to redirect_to(admin_local_events_path)
      expect(LocalEvent.where(id: event.id)).to_not exist

      log = Admin::ActionLog.find_by(action: 'destroy', target_type: 'LocalEvent', target_id: event.id)
      expect(log.human_identifier).to eq 'Furmeet'

      get admin_action_logs_path
      expect(response).to have_http_status(200)
      expect(response.body).to include('Furmeet')
    end
  end

  context 'when signed in as a regular user' do
    before { sign_in Fabricate(:user) }

    it 'is forbidden' do
      get admin_local_events_path
      expect(response).to have_http_status(403)

      post hide_admin_local_event_path(event.id)
      expect(response).to have_http_status(403)
      expect(event.reload).to_not be_hidden

      delete admin_local_event_path(event.id)
      expect(response).to have_http_status(403)
      expect(LocalEvent.where(id: event.id)).to exist
    end
  end

  context 'when FURSTODON_EVENTS_ENABLED is false' do
    include_context 'with local events enabled', mode: 'false'

    before { sign_in Fabricate(:admin_user) }

    it 'answers 404' do
      get admin_local_events_path

      expect(response).to have_http_status(404)
    end
  end

  context 'when FURSTODON_EVENTS_ENABLED is admins' do
    include_context 'with local events enabled', mode: 'admins'

    it 'answers 404 to moderators without an admin role' do
      sign_in Fabricate(:moderator_user)

      get admin_local_events_path

      expect(response).to have_http_status(404)
    end

    it 'works for admins' do
      sign_in Fabricate(:admin_user)

      get admin_local_events_path

      expect(response).to have_http_status(200)
    end
  end
end
