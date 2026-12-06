# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin Account Badges' do
  describe 'PUT /admin/accounts/:account_id/badge' do
    let(:account) { Fabricate(:account) }

    context 'when user is an admin' do
      let(:admin) { Fabricate(:admin_user) }

      before { sign_in admin }

      it 'sets the badge level and logs the action' do
        expect { put admin_account_badge_path(account.id, account: { badge_level: 'organization' }) }
          .to change { account.reload.badge_level }.from('unverified').to('organization')
          .and change(Admin::ActionLog.where(action: 'update_badge', target: account), :count).by(1)

        expect(response)
          .to redirect_to(admin_account_path(account.id))
      end

      it 'rejects an unknown badge level' do
        expect { put admin_account_badge_path(account.id, account: { badge_level: 'gold' }) }
          .to_not(change { account.reload.badge_level })

        expect(response)
          .to redirect_to(admin_account_path(account.id))
      end

      it 'refuses remote accounts' do
        remote = Fabricate(:account, domain: 'example.com')

        put admin_account_badge_path(remote.id, account: { badge_level: 'user' })

        expect(response)
          .to have_http_status(403)
        expect(remote.reload)
          .to be_badge_unverified
      end
    end

    context 'when user is not staff' do
      before { sign_in Fabricate(:user, role: UserRole.everyone) }

      it 'is forbidden' do
        put admin_account_badge_path(account.id, account: { badge_level: 'user' })

        expect(response)
          .to have_http_status(403)
        expect(account.reload)
          .to be_badge_unverified
      end
    end
  end
end
