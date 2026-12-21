# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin Account Name Tags' do
  let(:account) { Fabricate(:account) }

  before { account.set_custom_name_tag!('Spam here') }

  context 'when signed in as a moderator who can manage users' do
    before { sign_in Fabricate(:moderator_user) }

    it 'removes the tag and logs the removed text' do
      expect { delete admin_account_name_tag_path(account.id) }
        .to change { account.reload.name_tag_text }.from('Spam here').to(nil)
        .and change(Admin::ActionLog.where(action: 'remove_name_tag', target: account), :count).by(1)

      expect(response).to redirect_to(admin_account_path(account.id))

      log = Admin::ActionLog.find_by(action: 'remove_name_tag', target: account)
      expect(log.recorded_changes_format).to eq 'furstodon_name_tag_1.0'
      expect(log.recorded_changes).to include('text' => 'Spam here')
    end

    it 'does not log anything without a tag' do
      account.clear_name_tag!

      expect { delete admin_account_name_tag_path(account.id) }
        .to_not change(Admin::ActionLog, :count)
    end

    it 'shows the tag and the removal button on the account page, and the log entry' do
      get admin_account_path(account.id)
      expect(response.body).to include('Spam here', admin_account_name_tag_path(account.id))

      delete admin_account_name_tag_path(account.id)
      get admin_action_logs_path
      expect(response.body).to include('Spam here')
    end
  end

  context 'when signed in without the permission' do
    before { sign_in Fabricate(:user) }

    it 'is forbidden' do
      delete admin_account_name_tag_path(account.id)

      expect(response).to have_http_status(403)
      expect(account.reload.name_tag_text).to eq 'Spam here'
    end
  end
end
