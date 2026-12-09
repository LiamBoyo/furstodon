# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Account status item in the settings menu' do
  around do |example|
    ClimateControl.modify(FURSTODON_STANDING_ENABLED: feature_mode) { example.run }
  end

  let(:feature_mode) { 'true' }
  let(:user) { Fabricate(:user) }
  let(:menu_link) { "a[href='#{disputes_strikes_path}']" }

  def page
    response.parsed_body
  end

  before { sign_in user }

  context 'when the feature is on' do
    it 'shows the item under the account group even without strikes' do
      get edit_user_registration_path

      expect(user.account.strikes).to be_empty
      expect(page).to have_css("nav li#authorized_apps + li#account_status #{menu_link}", text: 'Account status')
    end

    it 'shows the item once when the account has strikes' do
      Fabricate(:account_warning, target_account: user.account)

      get edit_user_registration_path

      expect(page).to have_css("li#account_status #{menu_link}", count: 1)
    end

    it 'highlights only the account status item on the standing page' do
      get disputes_strikes_path

      expect(page).to have_css('li#account_status.selected')
      expect(page).to have_no_css('li#password.selected')
    end
  end

  context 'when the feature is limited to admins' do
    let(:feature_mode) { 'admins' }

    it 'hides the item from regular users' do
      get edit_user_registration_path

      expect(page).to have_no_css('li#account_status')
    end

    context 'with an admin' do
      let(:user) { Fabricate(:admin_user) }

      it 'shows the item' do
        get edit_user_registration_path

        expect(page).to have_css("li#account_status #{menu_link}")
      end
    end
  end

  context 'when the feature is off' do
    let(:feature_mode) { 'false' }

    it 'keeps the upstream menu' do
      Fabricate(:account_warning, target_account: user.account)

      get edit_user_registration_path

      expect(page).to have_no_css('li#account_status')
      expect(page).to have_no_css("nav #{menu_link}")
    end

    it 'keeps highlighting account settings on the strikes page' do
      get disputes_strikes_path

      expect(page).to have_css('li#password.selected')
    end
  end
end
