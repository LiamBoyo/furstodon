# frozen_string_literal: true

require 'rails_helper'

# Furstodon: the account standing and strike expiries are only for the account
# owner and moderators. Nothing of them federates or reaches the API.
RSpec.describe 'Account standing privacy', type: :request do
  around do |example|
    ClimateControl.modify(FURSTODON_STANDING_ENABLED: 'true') { example.run }
  end

  let(:user) { Fabricate(:user) }
  let(:account) { user.account }
  let!(:strike) do
    Fabricate(:account_warning, target_account: account, action: :silence, text: 'Secret moderation note', expires_at: Time.utc(2027, 3, 1, 12, 34, 56))
  end

  # Values only the standing or the expiry could put into a payload
  let(:leaks) { ['Secret moderation note', 'standing', 'at_risk', '2027-03-01'] }

  it 'keeps the actor that federates free of it' do
    json = serialized_record_json(account, ActivityPub::ActorSerializer, adapter: ActivityPub::Adapter).to_json

    expect(json).to_not include(*leaks)
  end

  it 'keeps the REST account free of it' do
    json = serialized_record_json(account, REST::AccountSerializer, options: { scope: user, scope_name: :current_user }).to_json

    expect(json).to_not include(*leaks)
  end

  it 'does not add the expiry to the REST strike' do
    json = serialized_record_json(strike, REST::AccountWarningSerializer, options: { scope: user, scope_name: :current_user })

    expect(json.keys).to_not include('expires_at')
    expect(json.to_json).to_not include('2027-03-01')
  end

  it 'keeps the web app initial state free of it' do
    sign_in user

    get '/home'

    initial_state = response.parsed_body.at_css('script#initial-state')&.text.to_s
    expect(initial_state).to be_present
    expect(initial_state).to_not include(*leaks)
  end
end
