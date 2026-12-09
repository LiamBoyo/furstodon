# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin strike expiry' do
  around do |example|
    ClimateControl.modify(FURSTODON_STANDING_ENABLED: feature_mode, FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS: nil) { example.run }
  end

  let(:feature_mode) { 'admins' }
  let(:moderator) { Fabricate(:moderator_user) }
  let(:target_account) { Fabricate(:user).account }

  before { sign_in moderator }

  def warn(**params)
    post admin_account_moderation_action_path(target_account.id),
         params: { admin_account_action: { type: 'none', text: 'Please stop', send_email_notification: '0', **params } }
  end

  context 'when the feature is on' do
    it 'offers the expiry choice on the moderation form' do
      get new_admin_account_moderation_action_path(target_account.id, type: 'none')

      expect(response).to have_http_status(200)
      expect(response.parsed_body)
        .to have_select('admin_account_action[expires_in_days]', options: ['Default (90 days)', '30 days', '90 days', '180 days', '365 days', 'Never expires'])
    end

    it 'saves the chosen expiry, logs it and shows it to moderators' do
      freeze_time do
        warn(expires_in_days: '30')

        expect(response).to redirect_to(admin_account_path(target_account.id))
        expect(target_account.strikes.sole.expires_at).to eq 30.days.from_now
      end

      get admin_action_logs_path
      expect(response.body).to include('Counts towards the account standing until:')

      get admin_account_path(target_account.id)
      expect(response.body).to include("Expires #{I18n.l(30.days.from_now.to_date)}")
    end
  end

  context 'when the feature is off' do
    let(:feature_mode) { 'false' }

    it 'shows no expiry choice and issues strikes without an expiry' do
      get new_admin_account_moderation_action_path(target_account.id, type: 'none')
      expect(response.parsed_body).to have_no_field('admin_account_action[expires_in_days]')

      warn(expires_in_days: '30')
      expect(target_account.strikes.sole.expires_at).to be_nil
    end
  end
end
