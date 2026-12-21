# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin Account Profiles' do
  around { |example| ClimateControl.modify(FURSTODON_ADMIN_PROFILE_EDIT_ENABLED: feature_mode) { example.run } }

  let(:feature_mode) { 'true' }
  let(:account) { Fabricate(:user, account_attributes: { display_name: 'Old Name', note: 'Old bio' }).account }

  def update_profile(target = account, **attributes)
    put admin_account_profile_path(target.id), params: { account_profile: attributes }
  end

  context 'when signed in as an admin' do
    before { sign_in Fabricate(:admin_user) }

    it 'updates the display name and bio, federates the change and logs both values' do
      expect { update_profile(display_name: 'New Name', note: "New\r\nbio", reason: 'Impersonation') }
        .to change { account.reload.display_name }.from('Old Name').to('New Name')
        .and change { account.reload.note }.from('Old bio').to("New\nbio")
        .and change(Admin::ActionLog.where(action: 'update_profile', target: account), :count).by(1)

      expect(response).to redirect_to(admin_account_path(account.id))
      expect(ActivityPub::UpdateDistributionWorker).to have_enqueued_sidekiq_job(account.id)

      log = Admin::ActionLog.find_by(action: 'update_profile', target: account)
      expect(log.recorded_changes_format).to eq 'furstodon_profile_1.0'
      expect(log.recorded_changes).to eq(
        'display_name' => ['Old Name', 'New Name'],
        'note' => ['Old bio', "New\nbio"],
        'reason' => 'Impersonation'
      )
    end

    it 'only records the fields that changed' do
      update_profile(display_name: 'Old Name', note: 'Another bio')

      log = Admin::ActionLog.find_by(action: 'update_profile', target: account)
      expect(log.recorded_changes).to eq('note' => ['Old bio', 'Another bio'], 'reason' => nil)
    end

    it 'does nothing when nothing changed' do
      expect { update_profile(display_name: 'Old Name', note: 'Old bio') }
        .to_not change(Admin::ActionLog, :count)

      expect(ActivityPub::UpdateDistributionWorker).to_not have_enqueued_sidekiq_job(account.id)
      expect(response).to redirect_to(admin_account_path(account.id))
    end

    it 'processes hashtags of the new bio like an edit by the owner' do
      update_profile(note: 'I like #furry art')

      expect(account.reload.tags.map(&:name)).to include('furry')
    end

    it 'refuses a display name over the limit without logging or federating' do
      expect { update_profile(display_name: 'a' * (Account::DISPLAY_NAME_LENGTH_LIMIT + 1)) }
        .to_not(change { account.reload.display_name })

      expect(Admin::ActionLog.where(action: 'update_profile')).to_not exist
      expect(ActivityPub::UpdateDistributionWorker).to_not have_enqueued_sidekiq_job(account.id)
      expect(flash[:alert]).to be_present
    end

    it 'shows the form and the log entry' do
      get admin_account_path(account.id)
      expect(response.body).to include(admin_account_profile_path(account.id))

      update_profile(display_name: 'New Name', reason: 'Impersonation')
      get admin_action_logs_path
      expect(response.body).to include('Old Name', 'New Name', 'Impersonation')
    end

    it 'refuses remote accounts' do
      remote = Fabricate(:account, domain: 'example.com', display_name: 'Remote')

      update_profile(remote, display_name: 'Changed')

      expect(response).to have_http_status(403)
      expect(remote.reload.display_name).to eq 'Remote'
    end

    it 'refuses the instance actor' do
      update_profile(Account.representative, display_name: 'Changed')

      expect(response).to have_http_status(403)
    end
  end

  context 'when signed in as a moderator' do
    before { sign_in Fabricate(:moderator_user) }

    it 'may edit a regular user' do
      update_profile(display_name: 'New Name')

      expect(account.reload.display_name).to eq 'New Name'
    end

    it 'may not edit an account with a higher role' do
      admin = Fabricate(:admin_user, account_attributes: { display_name: 'Admin' }).account

      update_profile(admin, display_name: 'Changed')

      expect(response).to have_http_status(403)
      expect(admin.reload.display_name).to eq 'Admin'
    end
  end

  context 'when signed in with a role that cannot manage users' do
    before { sign_in Fabricate(:user, role: Fabricate(:user_role, permissions_as_keys: [:manage_reports])) }

    it 'is forbidden' do
      update_profile(display_name: 'Changed')

      expect(response).to have_http_status(403)
      expect(account.reload.display_name).to eq 'Old Name'
    end
  end

  context 'when FURSTODON_ADMIN_PROFILE_EDIT_ENABLED is not true' do
    let(:feature_mode) { nil }

    before { sign_in Fabricate(:admin_user) }

    it 'answers 404 and hides the form' do
      update_profile(display_name: 'Changed')
      expect(response).to have_http_status(404)
      expect(account.reload.display_name).to eq 'Old Name'

      get admin_account_path(account.id)
      expect(response.body).to_not include(admin_account_profile_path(account.id))
    end
  end
end
