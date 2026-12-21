# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Commissions' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with commissions enabled'

  let(:account) { user.account }

  def put_commission(params)
    put '/api/v1/commission', headers: headers, params: params
  end

  describe 'GET /api/v1/commission' do
    it 'answers hidden by default' do
      get '/api/v1/commission', headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to eq(
        'commission' => { 'status' => 'hidden', 'note' => nil, 'url' => nil },
        'can_set' => true,
        'note_length_limit' => 200,
        'url_length_limit' => 500
      )
    end

    it 'keeps the note and link of a hidden status for the settings form' do
      account.set_commission!(status: nil, note: 'Back in spring', url: 'https://example.com')

      get '/api/v1/commission', headers: headers

      expect(response.parsed_body['commission']).to eq('status' => 'hidden', 'note' => 'Back in spring', 'url' => 'https://example.com')
    end
  end

  describe 'PUT /api/v1/commission' do
    it 'sets the status, note and link' do
      put_commission(status: 'open', note: '  Sketches‮ and refs ', url: 'https://example.com/tos')

      expect(response).to have_http_status(200)
      expect(response.parsed_body['commission']).to eq('status' => 'open', 'note' => 'Sketches and refs', 'url' => 'https://example.com/tos')
      expect(account.reload).to have_attributes(commission_status: 'open', commission_note: 'Sketches and refs')
    end

    it 'hides the status' do
      account.set_commission!(status: 'open', note: nil, url: nil)

      put_commission(status: 'hidden')

      expect(response).to have_http_status(200)
      expect(account.reload.commission_status).to be_nil
    end

    it 'refuses invalid input with a localized message and keeps the old values' do
      account.set_commission!(status: 'closed', note: 'Old', url: nil)

      put_commission(status: 'open', note: 'see www.example.com')
      expect(response).to have_http_status(422)
      expect(response.parsed_body['error']).to eq I18n.t('commissions.errors.note_has_link')

      put_commission(status: 'open', url: 'javascript:alert(1)')
      expect(response).to have_http_status(422)
      expect(response.parsed_body['details']).to have_key('url')

      put_commission(status: 'open', url: 'data:text/html,hi')
      expect(response).to have_http_status(422)

      put_commission(status: 'open', note: 'a' * 201)
      expect(response).to have_http_status(422)

      put_commission(status: 'sometimes')
      expect(response).to have_http_status(422)

      expect(account.reload).to have_attributes(commission_status: 'closed', commission_note: 'Old')
    end

    it 'answers in the language of the request' do
      put '/api/v1/commission', headers: headers.merge('Accept-Language' => 'hu'), params: { status: 'open', note: 'http://x.y' }

      expect(response.parsed_body['error']).to eq I18n.t('commissions.errors.note_has_link', locale: :hu)
    end

    it 'does not federate anything' do
      expect { put_commission(status: 'open', note: 'Hi') }
        .to not_change { ActivityPub::UpdateDistributionWorker.jobs.size }
        .and(not_change { ActivityPub::DeliveryWorker.jobs.size })
    end

    context 'with a read-only token' do
      include_context 'with API authentication', oauth_scopes: 'read'

      it 'is forbidden' do
        put_commission(status: 'open')

        expect(response).to have_http_status(403)
        expect(account.reload.commission_status).to be_nil
      end
    end
  end

  describe 'DELETE /api/v1/commission' do
    it 'goes back to hidden and removes the note and link' do
      account.set_commission!(status: 'open', note: 'Hi', url: 'https://example.com')

      delete '/api/v1/commission', headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body['commission']).to eq('status' => 'hidden', 'note' => nil, 'url' => nil)
      expect(account.reload).to have_attributes(commission_status: nil, commission_note: nil, commission_url: nil)
    end
  end

  context 'when commissions are for admins only' do
    include_context 'with commissions enabled', mode: 'admins'

    it 'does not let a regular user set a status, but lets them see and clear one' do
      put_commission(status: 'open')
      expect(response).to have_http_status(404)

      account.set_commission!(status: 'open', note: 'Earlier', url: nil)

      get '/api/v1/commission', headers: headers
      expect(response.parsed_body).to include('can_set' => false, 'commission' => include('note' => 'Earlier'))

      delete '/api/v1/commission', headers: headers
      expect(account.reload.commission_status).to be_nil
    end

    context 'with an admin' do
      let(:user) { Fabricate(:admin_user) }

      it 'lets them set a status' do
        put_commission(status: 'open')

        expect(response).to have_http_status(200)
      end
    end
  end

  context 'when commissions are switched off' do
    include_context 'with commissions enabled', mode: 'false'

    it 'answers 404' do
      get '/api/v1/commission', headers: headers
      expect(response).to have_http_status(404)

      put_commission(status: 'open')
      expect(response).to have_http_status(404)

      delete '/api/v1/commission', headers: headers
      expect(response).to have_http_status(404)
    end
  end

  it 'needs a signed-in user' do
    get '/api/v1/commission'

    expect(response).to have_http_status(401)
  end
end
