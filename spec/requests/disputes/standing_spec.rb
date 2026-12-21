# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Account standing page' do
  around do |example|
    ClimateControl.modify(FURSTODON_STANDING_ENABLED: feature_mode, FURSTODON_STANDING_THRESHOLDS: nil, FURSTODON_STANDING_WEIGHTS: nil) { example.run }
  end

  let(:feature_mode) { 'true' }
  let(:user) { Fabricate(:user) }
  let(:account) { user.account }

  def strike!(action, **attributes)
    Fabricate(:account_warning, target_account: account, action: action, **attributes)
  end

  def page
    response.parsed_body
  end

  context 'when signed out' do
    it 'redirects to sign in' do
      get disputes_strikes_path

      expect(response).to redirect_to(new_user_session_path)
    end
  end

  context 'when the feature is on' do
    before { sign_in user }

    it 'shows the ladder with the current level and the expiry note' do
      strike!(:none, text: 'Please tag your art', expires_at: 30.days.from_now)

      get disputes_strikes_path

      expect(response).to have_http_status(200)
      expect(page).to have_css('.account-standing__headline', text: 'Your account is: Warned')
      expect(page).to have_css('.account-standing__step', count: 5)
      expect(page).to have_css('.account-standing__step[aria-current="step"]', text: 'Warned')
      expect(page).to have_css('.account-standing__step--reached', text: 'All good')
      expect(page).to have_text('does not automatically lift a limit or suspension')
    end

    it 'lists active and expired violations with reason, dates and expiry' do
      active = strike!(:none, text: 'Please tag your art', expires_at: 30.days.from_now)
      expired = strike!(:delete_statuses, text: 'Old spam', expires_at: 2.days.ago)
      overruled = strike!(:silence, overruled_at: 1.day.ago)

      get disputes_strikes_path

      active_section, inactive_section = page.css('details.account-standing__section')

      expect(active_section['open']).to_not be_nil
      expect(active_section.at_css('summary').text).to include('Active violations (1)')
      expect(active_section.text).to include('Please tag your art', "Expires #{I18n.l(active.expires_at.to_date)}")
      expect(active_section.css('a').pluck('href')).to include(disputes_strike_path(active))

      expect(inactive_section['open']).to be_nil
      expect(inactive_section.at_css('summary').text).to include('Expired violations (2)')
      expect(inactive_section.text).to include('Old spam', "Expired #{I18n.l(expired.expires_at.to_date)}", 'Your appeal has been approved')
      expect(inactive_section.css('a').pluck('href')).to include(disputes_strike_path(overruled))
    end

    it 'shows a revoked strike among the expired ones, marked revoked, without an appeal' do
      revoked = strike!(:silence, text: 'Wrong account', revoked_at: 1.hour.ago, revoked_by_account: Fabricate(:admin_user).account, revocation_reason: 'Mistake')

      get disputes_strikes_path

      active_section, inactive_section = page.css('details.account-standing__section')
      expect(active_section.text).to_not include('Wrong account')
      expect(inactive_section.at_css('summary').text).to include('Expired violations (1)')
      expect(inactive_section).to have_css('.positive-hint', text: 'Revoked', visible: :all)
      expect(inactive_section).to have_no_css('.account-standing__strike__actions', visible: :all)
      expect(inactive_section.css('a').pluck('href')).to include(disputes_strike_path(revoked))
      expect(page).to have_css('.account-standing__headline', text: 'All good')
    end

    it 'offers the existing appeal only while a strike can be appealed' do
      appealable = strike!(:none)
      too_old = strike!(:none, created_at: 30.days.ago)
      appealed = strike!(:none)
      Fabricate(:appeal, strike: appealed, account: account)

      get disputes_strikes_path

      appeal_links = page.css('.account-standing__strike__actions a').pluck('href')
      expect(appeal_links).to eq [disputes_strike_path(appealable)]
      expect(appeal_links).to_not include(disputes_strike_path(too_old), disputes_strike_path(appealed))
      expect(page).to have_text('You have submitted an appeal')
    end

    it 'shows only the signed-in account’s strikes' do
      Fabricate(:account_warning, target_account: Fabricate(:account), text: 'Someone else')

      get disputes_strikes_path

      expect(page).to have_css('.account-standing__headline', text: 'All good')
      expect(response.body).to_not include('Someone else')
      expect(page).to have_text('You have no active violations.')
    end

    it 'shows the suspended level for a suspended account' do
      account.suspend!

      get disputes_strikes_path

      expect(page).to have_css('.account-standing__step[aria-current="step"]', text: 'Suspended')
    end

    it 'is not cached publicly' do
      get disputes_strikes_path

      expect(response.headers['Cache-Control']).to_not include('public')
    end
  end

  context 'when the feature is in admins mode' do
    let(:feature_mode) { 'admins' }

    it 'shows the standing page to admins' do
      sign_in Fabricate(:admin_user)

      get disputes_strikes_path

      expect(page).to have_css('.account-standing')
    end

    it 'keeps the upstream page for everyone else' do
      strike!(:none)
      sign_in user

      get disputes_strikes_path

      expect(page).to have_no_css('.account-standing')
      expect(page).to have_css('.strike-entry')
    end
  end

  context 'when the feature is off' do
    let(:feature_mode) { 'false' }

    it 'keeps the upstream page' do
      strike!(:none)
      sign_in user

      get disputes_strikes_path

      expect(page).to have_no_css('.account-standing')
      expect(page).to have_css('.strike-entry')
    end
  end
end
