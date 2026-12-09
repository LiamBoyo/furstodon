# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin account standing' do
  around do |example|
    ClimateControl.modify(FURSTODON_STANDING_ENABLED: feature_mode, FURSTODON_STANDING_THRESHOLDS: nil, FURSTODON_STANDING_WEIGHTS: nil) { example.run }
  end

  let(:feature_mode) { 'true' }
  let(:admin) { Fabricate(:admin_user) }
  let(:moderator) { Fabricate(:moderator_user) }
  let(:issuer) { Fabricate(:moderator_user, account_attributes: { username: 'issuing_mod' }).account }
  let(:account) { Fabricate(:user).account }
  let!(:strike) { Fabricate(:account_warning, account: issuer, target_account: account, action: :silence, created_at: 3.days.ago, expires_at: 30.days.from_now) }

  def page
    response.parsed_body
  end

  def change_expiry(expires_on, target = strike)
    patch expiry_admin_account_strike_path(account.id, target), params: { expires_on: expires_on }
  end

  def expire_now(target = strike)
    post expire_now_admin_account_strike_path(account.id, target)
  end

  def revoke(reason, target = strike)
    post revoke_admin_account_strike_path(account.id, target), params: { reason: reason }
  end

  def logs(action)
    Admin::ActionLog.where(action: action, target_type: 'AccountWarning', target_id: strike.id)
  end

  context 'when signed in as a moderator' do
    before { sign_in moderator }

    it 'shows the level and every strike with who issued it and when, without admin actions' do
      get admin_account_standing_path(account.id)

      expect(response).to have_http_status(200)
      expect(page).to have_css('.account-standing__headline', text: 'Standing: Limited (3 points)')
      expect(page).to have_css('.account-standing__strike__meta', text: /Issued by\s+issuing_mod/)
      expect(page).to have_css(".account-standing__strike__meta time[datetime='#{strike.created_at.iso8601}']")
      expect(page).to have_no_css('.account-standing__admin-actions')
    end

    it 'links to the page from the account page' do
      get admin_account_path(account.id)

      expect(page).to have_link('View account standing', href: admin_account_standing_path(account.id))
    end

    it 'cannot change the expiry, expire or revoke a strike' do
      change_expiry((Time.now.utc.to_date + 10).iso8601)
      expect(response).to have_http_status(403)

      expire_now
      expect(response).to have_http_status(403)

      revoke('Mistake')
      expect(response).to have_http_status(403)

      expect(strike.reload).to have_attributes(expires_at: be_within(1.second).of(30.days.from_now), revoked_at: nil)
      expect(Admin::ActionLog.where(target_type: 'AccountWarning')).to be_empty
    end
  end

  context 'when signed in as a regular user' do
    before { sign_in Fabricate(:user) }

    it 'cannot see the page' do
      get admin_account_standing_path(account.id)

      expect(response).to have_http_status(403)
    end
  end

  context 'when signed in as an admin' do
    before { sign_in admin }

    it 'shows the admin actions with the note on restrictions' do
      get admin_account_standing_path(account.id)

      expect(page).to have_css('.account-standing__admin-actions')
      expect(page).to have_button('Save expiry')
      expect(page).to have_button('Expire now')
      expect(page).to have_button('Revoke strike')
      expect(page).to have_css('.account-standing__admin-actions .hint', text: 'stays until you lift it with the usual account actions')
    end

    it 'changes the expiry and logs the old and new value' do
      new_date = Time.now.utc.to_date + 10
      old_expiry = strike.expires_at

      change_expiry(new_date.iso8601)

      expect(response).to redirect_to(admin_account_standing_path(account.id))
      expect(strike.reload.expires_at).to eq Time.utc(new_date.year, new_date.month, new_date.day)
      expect(logs('update_expiry').sole).to have_attributes(
        account: admin.account,
        recorded_changes_format: 'furstodon_strike_expiry_update_1.0',
        recorded_changes: include('mode' => 'change', 'strike_id' => strike.id.to_s, 'strike_action' => 'silence', 'from' => old_expiry.iso8601, 'to' => strike.expires_at.iso8601)
      )
    end

    it 'can make a strike never expire' do
      change_expiry('never')

      expect(strike.reload.expires_at).to be_nil
      expect(logs('update_expiry').sole.recorded_changes).to include('to' => nil)
    end

    it 'rejects a date in the past or too far ahead' do
      change_expiry(Time.now.utc.to_date.iso8601)
      change_expiry((Time.now.utc.to_date + 4000).iso8601)
      change_expiry('soon')

      expect(flash[:alert]).to be_present
      expect(strike.reload.expires_at).to be_within(1.second).of(30.days.from_now)
      expect(logs('update_expiry')).to be_empty
    end

    it 'expires a strike now, which no longer counts but keeps the limit' do
      account.silence!

      expire_now

      expect(strike.reload).to be_expired
      expect(logs('update_expiry').sole.recorded_changes).to include('mode' => 'expire_now')
      expect(account.reload).to be_silenced
    end

    it 'revokes a strike with a reason, logged, without lifting the limit' do
      account.silence!

      revoke('Issued to the wrong account')

      expect(response).to redirect_to(admin_account_standing_path(account.id))
      expect(strike.reload).to have_attributes(revoked?: true, revoked_by_account: admin.account, revocation_reason: 'Issued to the wrong account', overruled_at: nil)
      expect(logs('revoke').sole).to have_attributes(
        account: admin.account,
        human_identifier: account.acct,
        recorded_changes_format: 'furstodon_strike_revoke_1.0',
        recorded_changes: include('reason' => 'Issued to the wrong account', 'strike_id' => strike.id.to_s, 'strike_action' => 'silence')
      )
      expect(account.reload).to be_silenced

      get admin_account_standing_path(account.id)
      expect(page).to have_css('.account-standing__headline', text: 'Standing: Limited (0 points)')
      expect(page).to have_text('Issued to the wrong account')

      get admin_action_logs_path
      expect(response.body).to include('revoked a strike against', 'Issued to the wrong account')
    end

    it 'requires a reason to revoke' do
      revoke('   ')

      expect(flash[:alert]).to be_present
      expect(strike.reload).to_not be_revoked
      expect(logs('revoke')).to be_empty
    end

    it 'does not revoke twice' do
      revoke('Mistake')
      revoke('Again')

      expect(response).to have_http_status(403)
      expect(logs('revoke').count).to eq 1
    end

    it 'only finds strikes of the account in the URL' do
      other_strike = Fabricate(:account_warning, target_account: Fabricate(:account))

      revoke('Mistake', other_strike)

      expect(response).to have_http_status(404)
      expect(other_strike.reload).to_not be_revoked
    end
  end

  describe 'a pending appeal on a revoked strike' do
    let(:notice) { 'The strike has already been revoked' }

    before do
      Fabricate(:appeal, strike: strike, account: account)
      strike.revoke!(by: admin.account, reason: 'Mistake')
    end

    it 'is marked wherever staff see the appeal' do
      sign_in moderator

      get admin_account_standing_path(account.id)
      expect(page).to have_css('.revoked-appeal-notice', text: notice)

      get admin_account_path(account.id)
      expect(page).to have_css('.revoked-appeal-notice', text: notice)

      # The fabricated moderator role cannot manage appeals
      sign_in admin
      get admin_disputes_appeals_path
      expect(page).to have_css('.revoked-appeal-notice', text: notice)

      get disputes_strike_path(strike)
      expect(page).to have_css('.revoked-appeal-notice', text: notice)
    end

    it 'is not shown to the account owner on the strike page' do
      sign_in account.user

      get disputes_strike_path(strike)

      expect(response).to have_http_status(200)
      expect(page).to have_no_css('.revoked-appeal-notice')
    end

    it 'is not shown once the appeal is handled, or for strikes that are not revoked' do
      strike.appeal.reject!(admin.account)
      other = Fabricate(:account_warning, target_account: account)
      Fabricate(:appeal, strike: other, account: account)
      sign_in admin

      get admin_disputes_appeals_path
      expect(page).to have_css('.log-entry', count: 1)
      expect(page).to have_no_css('.revoked-appeal-notice')

      get admin_disputes_appeals_path(status: 'rejected')
      expect(page).to have_css('.log-entry', count: 1)
      expect(page).to have_no_css('.revoked-appeal-notice')

      get admin_account_standing_path(account.id)
      expect(page).to have_no_css('.revoked-appeal-notice')
    end
  end

  context 'when the feature is off' do
    let(:feature_mode) { 'false' }

    before { sign_in admin }

    it 'answers 404 and hides the link' do
      get admin_account_standing_path(account.id)
      expect(response).to have_http_status(404)

      revoke('Mistake')
      expect(response).to have_http_status(404)

      get admin_account_path(account.id)
      expect(page).to have_no_link('View account standing')
    end
  end
end
