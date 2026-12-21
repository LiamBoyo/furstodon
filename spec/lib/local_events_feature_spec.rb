# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LocalEventsFeature do
  let(:admin) { Fabricate(:admin_user) }
  let(:owner) { Fabricate(:owner_user) }
  let(:moderator) { Fabricate(:moderator_user) }
  let(:user) { Fabricate(:user) }

  def with_mode(value, &block)
    ClimateControl.modify(FURSTODON_EVENTS_ENABLED: value, &block)
  end

  describe '.mode' do
    it 'defaults to false when unset' do
      with_mode(nil) { expect(described_class.mode).to eq 'false' }
    end

    it 'falls back to false for unknown values' do
      with_mode('yes') { expect(described_class.mode).to eq 'false' }
      with_mode('') { expect(described_class.mode).to eq 'false' }
    end

    it 'accepts the known values regardless of case and spacing' do
      with_mode(' Admins ') { expect(described_class.mode).to eq 'admins' }
      with_mode('TRUE') { expect(described_class.mode).to eq 'true' }
    end
  end

  describe '.enabled_for?' do
    it 'is off for everyone when false' do
      with_mode('false') do
        expect(described_class.enabled_for?(nil)).to be false
        expect(described_class.enabled_for?(user)).to be false
        expect(described_class.enabled_for?(admin)).to be false
      end
    end

    it 'is on for admin roles only when admins' do
      with_mode('admins') do
        expect(described_class.enabled_for?(nil)).to be false
        expect(described_class.enabled_for?(user)).to be false
        expect(described_class.enabled_for?(moderator)).to be false
        expect(described_class.enabled_for?(admin)).to be true
        expect(described_class.enabled_for?(owner)).to be true
      end
    end

    it 'is on for everyone, logged out included, when true' do
      with_mode('true') do
        expect(described_class.enabled_for?(nil)).to be true
        expect(described_class.enabled_for?(user)).to be true
      end
    end
  end
end
