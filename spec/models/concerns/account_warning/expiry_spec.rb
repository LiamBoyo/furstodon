# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AccountWarning::Expiry do
  let(:account) { Fabricate(:account) }

  let!(:never_expiring) { Fabricate(:account_warning, target_account: account, expires_at: nil) }
  let!(:not_yet_expired) { Fabricate(:account_warning, target_account: account, expires_at: 1.day.from_now) }
  let!(:expired) { Fabricate(:account_warning, target_account: account, expires_at: 1.day.ago) }
  let!(:overruled) { Fabricate(:account_warning, target_account: account, expires_at: nil, overruled_at: 1.hour.ago) }

  describe 'scopes' do
    it 'splits strikes into active and inactive ones' do
      expect(AccountWarning.standing_active).to contain_exactly(never_expiring, not_yet_expired)
      expect(AccountWarning.standing_inactive).to contain_exactly(expired, overruled)
    end
  end

  describe '#expired? and #standing_active?' do
    it 'tells active strikes from expired and overruled ones' do
      expect([never_expiring, not_yet_expired].map(&:expired?)).to all(be false)
      expect(expired.expired?).to be true
      expect(overruled.expired?).to be false

      expect([never_expiring, not_yet_expired].map(&:standing_active?)).to all(be true)
      expect([expired, overruled].map(&:standing_active?)).to all(be false)
    end

    it 'treats a strike as expired from its expiry time on' do
      # travel_to drops sub-second precision
      not_yet_expired.update!(expires_at: 1.day.from_now.change(usec: 0))

      travel_to(not_yet_expired.expires_at) do
        expect(not_yet_expired.reload.expired?).to be true
        expect(AccountWarning.standing_active).to_not include(not_yet_expired)
        expect(AccountWarning.standing_inactive).to include(not_yet_expired)
      end
    end
  end
end
