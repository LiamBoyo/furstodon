# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Standing::AccountWarningPolicy do
  subject { described_class }

  around { |example| ClimateControl.modify(FURSTODON_STANDING_ENABLED: feature_mode) { example.run } }

  let(:feature_mode) { 'true' }
  let(:admin) { Fabricate(:admin_user).account }
  let(:moderator) { Fabricate(:moderator_user).account }
  let(:user) { Fabricate(:user).account }
  let(:strike) { Fabricate(:account_warning) }

  permissions :update_expiry?, :revoke? do
    it 'permits admins' do
      expect(subject).to permit(admin, strike)
    end

    it 'denies moderators and everyone else' do
      expect(subject).to_not permit(moderator, strike)
      expect(subject).to_not permit(user, strike)
      expect(subject).to_not permit(nil, strike)
    end

    it 'denies a revoked strike' do
      strike.revoke!(by: admin, reason: 'Mistake')

      expect(subject).to_not permit(admin, strike)
    end

    context 'when the feature is off' do
      let(:feature_mode) { 'false' }

      it 'denies admins too' do
        expect(subject).to_not permit(admin, strike)
      end
    end
  end

  permissions :update_expiry? do
    it 'denies a strike overruled by an approved appeal' do
      strike.update!(overruled_at: Time.now.utc)

      expect(subject).to_not permit(admin, strike)
    end
  end

  permissions :revoke? do
    it 'permits revoking a strike overruled by an approved appeal' do
      strike.update!(overruled_at: Time.now.utc)

      expect(subject).to permit(admin, strike)
    end
  end
end
