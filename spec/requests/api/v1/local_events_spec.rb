# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::LocalEvents' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with local events enabled'

  let(:organizer) { Fabricate(:user).account }

  describe 'GET /api/v1/local_events' do
    it 'lists upcoming public events in chronological order with counts' do
      later = Fabricate(:local_event, account: organizer, title: 'Later', starts_at: 3.days.from_now)
      sooner = Fabricate(:local_event, account: organizer, title: 'Sooner', starts_at: 1.day.from_now)
      Fabricate(:local_event, account: organizer, visibility: 'private')
      Fabricate(:local_event, account: organizer, hidden_at: Time.now.utc)
      Fabricate(:local_event, account: organizer, starts_at: 3.hours.ago, ends_at: 1.hour.ago)
      Fabricate(:local_event_participation, local_event: sooner, status: 'interested')
      Fabricate(:local_event_participation, local_event: sooner, status: 'going')
      Fabricate(:local_event_participation, local_event: sooner, account: user.account, status: 'going')

      get '/api/v1/local_events', headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body.pluck(:slug)).to eq [sooner.slug, later.slug]
      expect(response.parsed_body.first)
        .to include(title: 'Sooner', interested_count: 1, going_count: 2, participants_count: 3, participation: 'going')
      expect(response.parsed_body.first[:account]).to include(id: organizer.id.to_s)
    end

    it 'respects the limit' do
      Fabricate.times(3, :local_event, account: organizer)

      get '/api/v1/local_events', headers: headers, params: { limit: 2 }

      expect(response.parsed_body.size).to eq 2
    end

    it 'leaves out events of organizers who block the user' do
      Fabricate(:local_event, account: organizer)
      organizer.block!(user.account)

      get '/api/v1/local_events', headers: headers

      expect(response.parsed_body).to be_empty
    end

    it 'lists own events, private and hidden ones included, with scope=mine' do
      own = Fabricate(:local_event, account: user.account, visibility: 'private', hidden_at: Time.now.utc)
      Fabricate(:local_event, account: organizer)

      get '/api/v1/local_events', headers: headers, params: { scope: 'mine' }

      expect(response.parsed_body.pluck(:slug)).to eq [own.slug]
      expect(response.parsed_body.first).to include(hidden: true, visibility: 'private')
    end

    it 'lists private events the user is invited to with scope=invited' do
      invited = Fabricate(:local_event, account: organizer, visibility: 'private')
      Fabricate(:local_event_invitation, local_event: invited, account: user.account)
      Fabricate(:local_event, account: organizer, visibility: 'private')

      get '/api/v1/local_events', headers: headers, params: { scope: 'invited' }

      expect(response.parsed_body.pluck(:slug)).to eq [invited.slug]
    end

    it 'requires a signed-in user' do
      get '/api/v1/local_events'

      expect(response).to have_http_status(401)
    end
  end

  describe 'GET /api/v1/local_events/:slug' do
    let(:public_event) { Fabricate(:local_event, account: organizer, title: 'Public meet') }
    let(:private_event) { Fabricate(:local_event, account: organizer, title: 'Private meet', visibility: 'private') }

    it 'shows a public event to logged-out visitors' do
      get "/api/v1/local_events/#{public_event.slug}"

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to include(slug: public_event.slug, title: 'Public meet', participation: nil)
    end

    it 'answers 404 for a private event to logged-out visitors and strangers' do
      get "/api/v1/local_events/#{private_event.slug}"
      expect(response).to have_http_status(404)

      get "/api/v1/local_events/#{private_event.slug}", headers: headers
      expect(response).to have_http_status(404)
      expect(response.body).to_not include('Private meet')
    end

    it 'shows a private event to an invited account' do
      Fabricate(:local_event_invitation, local_event: private_event, account: user.account)

      get "/api/v1/local_events/#{private_event.slug}", headers: headers

      expect(response).to have_http_status(200)
    end

    it 'answers 404 for a hidden event' do
      public_event.update!(hidden_at: Time.now.utc)

      get "/api/v1/local_events/#{public_event.slug}", headers: headers

      expect(response).to have_http_status(404)
    end

    it 'answers 404 for an unknown slug' do
      get '/api/v1/local_events/nope', headers: headers

      expect(response).to have_http_status(404)
    end
  end

  describe 'GET /api/v1/local_events/:slug short name' do
    it 'includes the short name' do
      event = Fabricate(:local_event, account: organizer, short_tag: 'MFF')

      get "/api/v1/local_events/#{event.slug}", headers: headers

      expect(response.parsed_body).to include(short_tag: 'MFF')
    end
  end

  describe 'POST /api/v1/local_events' do
    let(:params) do
      {
        title: 'Őszi furmeet',
        description: 'Bring snacks',
        starts_at: 2.days.from_now.iso8601,
        ends_at: (2.days.from_now + 3.hours).iso8601,
        location: 'Budapest',
        url: 'https://example.com/meet',
        visibility: 'public',
      }
    end

    it 'creates an event owned by the user' do
      expect { post '/api/v1/local_events', headers: headers, params: params }
        .to change(LocalEvent, :count).by(1)

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to include(slug: 'oszi-furmeet', title: 'Őszi furmeet', visibility: 'public')
      expect(LocalEvent.last.account).to eq user.account
    end

    it 'does not federate anything' do
      expect { post '/api/v1/local_events', headers: headers, params: params }
        .to not_change { ActivityPub::DeliveryWorker.jobs.size }
        .and(not_change { ActivityPub::LowPriorityDeliveryWorker.jobs.size })
        .and(not_change(Status, :count))
    end

    it 'accepts explicit nulls for optional text fields' do
      post '/api/v1/local_events', headers: headers, params: params.merge(description: nil, location: nil, url: nil), as: :json

      expect(response).to have_http_status(200)
      expect(LocalEvent.last).to have_attributes(description: '', location: '', url: nil)
    end

    it 'saves a normalized short name and returns it' do
      post '/api/v1/local_events', headers: headers, params: params.merge(short_tag: "  \u{1F51C} MFF\n26 ")

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to include(short_tag: 'MFF 26')
      expect(LocalEvent.last.short_tag).to eq 'MFF 26'
    end

    it 'leaves the short name empty when not given' do
      post '/api/v1/local_events', headers: headers, params: params

      expect(response.parsed_body).to include(short_tag: nil)
    end

    it 'answers 422 for a short name over the limit' do
      expect { post '/api/v1/local_events', headers: headers, params: params.merge(short_tag: 'A' * (LocalEvent::SHORT_TAG_LENGTH_LIMIT + 1)) }
        .to_not change(LocalEvent, :count)

      expect(response).to have_http_status(422)
    end

    it 'answers 422 for invalid data' do
      post '/api/v1/local_events', headers: headers, params: params.merge(title: '', visibility: 'unlisted')

      expect(response).to have_http_status(422)
    end

    it 'answers 403 for an account barred from creating events' do
      Fabricate(:local_event_creation_block, account: user.account)

      expect { post '/api/v1/local_events', headers: headers, params: params }
        .to_not change(LocalEvent, :count)

      expect(response).to have_http_status(403)
    end

    context 'without the write scope' do
      let(:scopes) { 'read' }

      it 'is forbidden' do
        post '/api/v1/local_events', headers: headers, params: params

        expect(response).to have_http_status(403)
      end
    end
  end

  describe 'PUT /api/v1/local_events/:slug' do
    it 'lets the organizer edit the event without changing the slug' do
      event = Fabricate(:local_event, account: user.account, title: 'Furmeet')

      put "/api/v1/local_events/#{event.slug}", headers: headers, params: { title: 'Furmeet 2', visibility: 'private' }

      expect(response).to have_http_status(200)
      expect(event.reload).to have_attributes(title: 'Furmeet 2', slug: 'furmeet', visibility: 'private')
    end

    it 'sets and clears the short name' do
      event = Fabricate(:local_event, account: user.account)

      put "/api/v1/local_events/#{event.slug}", headers: headers, params: { short_tag: 'MFF' }

      expect(response.parsed_body).to include(short_tag: 'MFF')
      expect(event.reload.short_tag).to eq 'MFF'

      put "/api/v1/local_events/#{event.slug}", headers: headers, params: { short_tag: '' }

      expect(response.parsed_body).to include(short_tag: nil)
      expect(event.reload.short_tag).to be_nil
    end

    it 'is forbidden for anyone else' do
      event = Fabricate(:local_event, account: organizer, title: 'Furmeet')

      put "/api/v1/local_events/#{event.slug}", headers: headers, params: { title: 'Hijacked' }

      expect(response).to have_http_status(403)
      expect(event.reload.title).to eq 'Furmeet'
    end
  end

  describe 'DELETE /api/v1/local_events/:slug' do
    it 'lets the organizer delete the event' do
      event = Fabricate(:local_event, account: user.account)

      delete "/api/v1/local_events/#{event.slug}", headers: headers

      expect(response).to have_http_status(200)
      expect(LocalEvent.where(id: event.id)).to_not exist
    end

    it 'is forbidden for anyone else' do
      event = Fabricate(:local_event, account: organizer)

      delete "/api/v1/local_events/#{event.slug}", headers: headers

      expect(response).to have_http_status(403)
      expect(LocalEvent.where(id: event.id)).to exist
    end
  end

  describe 'kill switch' do
    let(:event) { Fabricate(:local_event, account: organizer) }

    context 'when FURSTODON_EVENTS_ENABLED is false' do
      include_context 'with local events enabled', mode: 'false'

      it 'answers 404 everywhere' do
        get '/api/v1/local_events', headers: headers
        expect(response).to have_http_status(404)

        get "/api/v1/local_events/#{event.slug}"
        expect(response).to have_http_status(404)

        post '/api/v1/local_events', headers: headers, params: { title: 'x', starts_at: 1.day.from_now.iso8601 }
        expect(response).to have_http_status(404)
      end
    end

    context 'when FURSTODON_EVENTS_ENABLED is unset' do
      around { |example| ClimateControl.modify(FURSTODON_EVENTS_ENABLED: nil) { example.run } }

      it 'answers 404' do
        get "/api/v1/local_events/#{event.slug}", headers: headers

        expect(response).to have_http_status(404)
      end
    end

    context 'when FURSTODON_EVENTS_ENABLED is admins' do
      include_context 'with local events enabled', mode: 'admins'

      it 'answers 404 to regular and logged-out users' do
        get "/api/v1/local_events/#{event.slug}", headers: headers
        expect(response).to have_http_status(404)

        get "/api/v1/local_events/#{event.slug}"
        expect(response).to have_http_status(404)
      end

      context 'with an admin' do
        let(:user) { Fabricate(:admin_user) }

        it 'shows the event to the admin' do
          get "/api/v1/local_events/#{event.slug}", headers: headers

          expect(response).to have_http_status(200)
        end
      end
    end
  end

  describe 'name tag fields' do
    let(:event) { Fabricate(:local_event, account: organizer, short_tag: 'MFF') }

    context 'when name tags are enabled' do
      include_context 'with name tags enabled'

      it 'gives the tag text and whether the current account shows it' do
        get "/api/v1/local_events/#{event.slug}", headers: headers
        expect(response.parsed_body).to include('name_tag_text' => 'MFF', 'in_my_name_tag' => false)

        user.account.set_event_name_tag!(event)

        get "/api/v1/local_events/#{event.slug}", headers: headers
        expect(response.parsed_body).to include('in_my_name_tag' => true)
      end

      it 'gives no text for a private event without a short tag' do
        private_event = Fabricate(:local_event, account: user.account, title: 'Secret', visibility: 'private')

        get "/api/v1/local_events/#{private_event.slug}", headers: headers

        expect(response.parsed_body).to include('name_tag_text' => nil)
      end
    end

    it 'leaves the fields out when name tags are off' do
      get "/api/v1/local_events/#{event.slug}", headers: headers

      expect(response.parsed_body).to_not have_key('name_tag_text')
    end
  end
end
