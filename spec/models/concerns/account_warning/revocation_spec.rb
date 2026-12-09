# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AccountWarning::Revocation do
  let(:admin) { Fabricate(:admin_user).account }
  let(:target_user) { Fabricate(:user) }
  let(:strike) { Fabricate(:account_warning, target_account: target_user.account, action: :silence) }

  describe '#revoke!' do
    it 'keeps the strike and records who revoked it, when and why' do
      freeze_time do
        strike.revoke!(by: admin, reason: '  Issued by mistake  ')

        expect(strike.reload).to have_attributes(
          revoked?: true,
          revoked_at: Time.now.utc,
          revoked_by_account: admin,
          revocation_reason: 'Issued by mistake'
        )
      end
      expect(AccountWarning.exists?(strike.id)).to be true
    end

    it 'does not touch the appeal state' do
      strike.revoke!(by: admin, reason: 'Mistake')

      expect(strike.reload.overruled_at).to be_nil
      expect(strike).to_not be_overruled
    end

    it 'requires a reason of limited length' do
      expect { strike.revoke!(by: admin, reason: ' ') }.to raise_error(ActiveRecord::RecordInvalid)
      expect { strike.revoke!(by: admin, reason: 'x' * 501) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(strike.reload).to_not be_revoked
    end
  end

  describe 'standing' do
    it 'stops counting a revoked strike' do
      strike.revoke!(by: admin, reason: 'Mistake')

      expect(strike).to_not be_standing_active
      expect(AccountWarning.standing_active).to_not include(strike)
      expect(AccountWarning.standing_inactive).to include(strike)
    end
  end

  describe 'Account#previous_strikes_count' do
    it 'leaves out revoked strikes, as it does overruled ones' do
      Fabricate(:account_warning, target_account: target_user.account)
      Fabricate(:account_warning, target_account: target_user.account, overruled_at: 1.day.ago)
      strike.revoke!(by: admin, reason: 'Mistake')

      expect(target_user.account.previous_strikes_count).to eq 1
    end
  end

  describe 'appeals' do
    it 'cannot be appealed once revoked' do
      policy = AccountWarningPolicy.new(target_user.account, strike)
      expect(policy.appeal?).to be true

      strike.revoke!(by: admin, reason: 'Mistake')

      expect(AccountWarningPolicy.new(target_user.account, strike).appeal?).to be false
    end
  end
end
