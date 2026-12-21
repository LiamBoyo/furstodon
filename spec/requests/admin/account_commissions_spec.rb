# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin Account Commissions' do
  let(:account) { Fabricate(:account) }

  before { account.set_commission!(status: 'open', note: 'Cheap art', url: 'https://example.com/spam') }

  context 'when signed in as a moderator who can manage users' do
    before { sign_in Fabricate(:moderator_user) }

    it 'resets the status and logs the old values' do
      expect { delete admin_account_commission_path(account.id) }
        .to change { account.reload.commission_status }.from('open').to(nil)
        .and change(Admin::ActionLog.where(action: 'reset_commission', target: account), :count).by(1)

      expect(response).to redirect_to(admin_account_path(account.id))
      expect(account).to have_attributes(commission_note: nil, commission_url: nil)

      log = Admin::ActionLog.find_by(action: 'reset_commission', target: account)
      expect(log.recorded_changes_format).to eq 'furstodon_commission_1.0'
      expect(log.recorded_changes).to eq('status' => 'open', 'note' => 'Cheap art', 'url' => 'https://example.com/spam')
    end

    it 'also resets a hidden status that still has a note' do
      account.set_commission!(status: nil, note: 'Hidden spam', url: nil)

      expect { delete admin_account_commission_path(account.id) }
        .to change { account.reload.commission_note }.to(nil)

      expect(Admin::ActionLog.find_by(action: 'reset_commission', target: account).recorded_changes).to include('status' => 'hidden')
    end

    it 'does not log anything when there is nothing to reset' do
      account.clear_commission!

      expect { delete admin_account_commission_path(account.id) }
        .to_not change(Admin::ActionLog, :count)
    end

    it 'shows the status, a safe link and the reset button on the account page, and the log entry' do
      get admin_account_path(account.id)

      expect(response.body).to include('Cheap art', admin_account_commission_path(account.id))
      link = response.parsed_body.at_css('a[href="https://example.com/spam"]')
      expect(link['rel']).to eq 'noopener nofollow ugc'
      expect(link['target']).to eq '_blank'

      delete admin_account_commission_path(account.id)
      get admin_action_logs_path
      expect(response.body).to include('Cheap art', 'https://example.com/spam')
    end

    it 'does not turn a stored unsafe link into a link' do
      account.update_columns(commission_url: 'javascript:alert(1)')

      get admin_account_path(account.id)

      expect(response.parsed_body.at_css('a[href^="javascript"]')).to be_nil
    end

    it 'does not offer a reset for remote accounts' do
      remote = Fabricate(:account, domain: 'example.com', commission_status: 'open')

      delete admin_account_commission_path(remote.id)

      expect(response).to have_http_status(403)
    end
  end

  context 'when signed in without the permission' do
    before { sign_in Fabricate(:user) }

    it 'is forbidden' do
      delete admin_account_commission_path(account.id)

      expect(response).to have_http_status(403)
      expect(account.reload.commission_status).to eq 'open'
    end
  end
end
