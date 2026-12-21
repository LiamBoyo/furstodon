# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::NameTags' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with local events enabled'
  include_context 'with name tags enabled'

  let(:account) { user.account }
  let(:event) { Fabricate(:local_event, short_tag: 'MFF', starts_at: 2.days.from_now, ends_at: 4.days.from_now) }

  def put_tag(params)
    put '/api/v1/name_tag', headers: headers, params: params
  end

  describe 'GET /api/v1/name_tag' do
    it 'answers without a tag' do
      get '/api/v1/name_tag', headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to eq('name_tag' => nil, 'can_set' => true, 'text_length_limit' => 20)
    end

    it 'leaves out an expired tag' do
      account.set_custom_name_tag!('Old', expires_at: 1.minute.from_now)

      travel_to(2.minutes.from_now) do
        get '/api/v1/name_tag', headers: headers
      end

      expect(response.parsed_body['name_tag']).to be_nil
    end
  end

  describe 'PUT /api/v1/name_tag with an event' do
    it 'sets the tag from an event the account marked' do
      Fabricate(:local_event_participation, local_event: event, account: account, status: 'going')

      put_tag(local_event_id: event.id)

      expect(response).to have_http_status(200)
      expect(response.parsed_body['name_tag']).to include(
        'text' => 'MFF', 'source' => 'event', 'local_event_id' => event.id.to_s, 'event_slug' => event.slug
      )
      expect(account.reload.name_tag_expires_at).to be_within(1.second).of(event.ends_at + 1.day)
    end

    it 'needs an "interested" or "going" mark' do
      put_tag(local_event_id: event.id)

      expect(response).to have_http_status(422)
      expect(account.reload.name_tag_text).to be_nil
    end

    it 'falls back to the shortened title of a public event' do
      event.update!(title: 'Midwest FurFest 2026', short_tag: nil)
      Fabricate(:local_event_participation, local_event: event, account: account)

      put_tag(local_event_id: event.id)

      expect(response.parsed_body.dig('name_tag', 'text')).to eq 'Midwest Fur…'
    end

    context 'with a private event' do
      let(:private_event) { Fabricate(:local_event, title: 'Secret party', visibility: 'private', short_tag: nil) }

      before do
        Fabricate(:local_event_invitation, local_event: private_event, account: account)
        Fabricate(:local_event_participation, local_event: private_event, account: account)
      end

      it 'refuses when the organizer set no short tag, and never uses the title' do
        put_tag(local_event_id: private_event.id)

        expect(response).to have_http_status(422)
        expect(account.reload.name_tag_text).to be_nil
      end

      it "uses the organizer's short tag, without a link" do
        private_event.update!(short_tag: 'Party')

        put_tag(local_event_id: private_event.id)

        expect(response).to have_http_status(200)
        expect(response.parsed_body['name_tag']).to include('text' => 'Party', 'event_slug' => nil)
      end
    end

    it 'answers 404 for a private event the account cannot see' do
      hidden_from_me = Fabricate(:local_event, visibility: 'private', short_tag: 'X')

      put_tag(local_event_id: hidden_from_me.id)

      expect(response).to have_http_status(404)
    end

    it 'refuses an event that is over' do
      past = Fabricate(:local_event, short_tag: 'Old', starts_at: 3.hours.ago, ends_at: 1.hour.ago)
      Fabricate(:local_event_participation, local_event: past, account: account)

      put_tag(local_event_id: past.id)

      expect(response).to have_http_status(422)
    end

    it 'is removed when the mark is withdrawn' do
      Fabricate(:local_event_participation, local_event: event, account: account)
      put_tag(local_event_id: event.id)

      delete "/api/v1/local_events/#{event.slug}/participation", headers: headers

      expect(account.reload.name_tag_text).to be_nil
    end

    it 'stays when the mark switches between interested and going' do
      Fabricate(:local_event_participation, local_event: event, account: account)
      put_tag(local_event_id: event.id)

      post "/api/v1/local_events/#{event.slug}/participation", headers: headers, params: { status: 'going' }

      expect(account.reload.name_tag_text).to eq 'MFF'
    end
  end

  describe 'PUT /api/v1/name_tag with custom text' do
    it 'sets a normalized plain-text tag with an optional expiry' do
      expires_at = 3.days.from_now.change(usec: 0)

      put_tag(text: "  Ask\u202E me   about \u{1F51C} foxes ", expires_at: expires_at.iso8601)

      expect(response).to have_http_status(200)
      expect(response.parsed_body['name_tag']).to include('text' => 'Ask me about foxes', 'source' => 'custom', 'event_slug' => nil)
      expect(account.reload.name_tag_expires_at).to eq expires_at
    end

    it 'enforces the length limit' do
      put_tag(text: 'x' * 21)

      expect(response).to have_http_status(422)
    end

    it 'refuses blank text' do
      put_tag(text: " \u{1F51C} ")

      expect(response).to have_http_status(422)
    end

    it 'refuses an expiry in the past or more than a year away' do
      put_tag(text: 'Hi', expires_at: 1.hour.ago.iso8601)
      expect(response).to have_http_status(422)

      put_tag(text: 'Hi', expires_at: 2.years.from_now.iso8601)
      expect(response).to have_http_status(422)

      put_tag(text: 'Hi', expires_at: 'soon')
      expect(response).to have_http_status(422)
    end

    it 'does not federate anything' do
      expect { put_tag(text: 'Hi') }
        .to not_change { ActivityPub::UpdateDistributionWorker.jobs.size }
        .and(not_change { ActivityPub::DeliveryWorker.jobs.size })
    end
  end

  describe 'DELETE /api/v1/name_tag' do
    it 'removes the tag' do
      account.set_custom_name_tag!('Hi')

      delete '/api/v1/name_tag', headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body['name_tag']).to be_nil
      expect(account.reload.name_tag_text).to be_nil
    end
  end

  context 'when name tags are for admins only' do
    include_context 'with name tags enabled', mode: 'admins'

    it 'does not let a regular user set a tag, but lets them see and remove one' do
      put_tag(text: 'Hi')
      expect(response).to have_http_status(404)

      account.set_custom_name_tag!('Earlier')

      get '/api/v1/name_tag', headers: headers
      expect(response.parsed_body).to include('can_set' => false, 'name_tag' => include('text' => 'Earlier'))

      delete '/api/v1/name_tag', headers: headers
      expect(account.reload.name_tag_text).to be_nil
    end

    context 'with an admin' do
      let(:user) { Fabricate(:admin_user) }

      it 'lets them set a tag' do
        put_tag(text: 'Hi')

        expect(response).to have_http_status(200)
      end
    end
  end

  context 'when name tags are switched off' do
    include_context 'with name tags enabled', mode: 'false'

    it 'answers 404' do
      get '/api/v1/name_tag', headers: headers
      expect(response).to have_http_status(404)

      put_tag(text: 'Hi')
      expect(response).to have_http_status(404)
    end
  end

  it 'needs a signed-in user' do
    get '/api/v1/name_tag'

    expect(response).to have_http_status(401)
  end
end
