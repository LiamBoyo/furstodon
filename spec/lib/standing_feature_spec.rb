# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StandingFeature do
  def with_env(values, &block)
    ClimateControl.modify(values, &block)
  end

  let(:admin) { Fabricate(:admin_user) }
  let(:user) { Fabricate(:user) }

  describe 'mode' do
    it 'is off when unset or set to an unknown value' do
      with_env(FURSTODON_STANDING_ENABLED: nil) do
        expect(described_class.mode).to eq 'false'
        expect(described_class.enabled?).to be false
        expect(described_class.visible_to?(admin)).to be false
      end
      with_env(FURSTODON_STANDING_ENABLED: 'maybe') { expect(described_class.mode).to eq 'false' }
    end

    it 'shows the page only to admins in admins mode' do
      with_env(FURSTODON_STANDING_ENABLED: ' Admins ') do
        expect(described_class.enabled?).to be true
        expect(described_class.visible_to?(admin)).to be true
        expect(described_class.visible_to?(user)).to be false
        expect(described_class.visible_to?(nil)).to be false
      end
    end

    it 'shows the page to every signed-in user when true' do
      with_env(FURSTODON_STANDING_ENABLED: 'true') do
        expect(described_class.visible_to?(user)).to be true
        expect(described_class.visible_to?(nil)).to be false
      end
    end
  end

  describe 'settings' do
    it 'uses the defaults when unset' do
      with_env(FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS: nil, FURSTODON_STANDING_THRESHOLDS: nil, FURSTODON_STANDING_WEIGHTS: nil) do
        expect(described_class.default_expiry_days).to eq 90
        expect(described_class.thresholds).to eq [1, 3, 6]
        expect(described_class.weights).to eq described_class::DEFAULT_WEIGHTS
      end
    end

    it 'reads valid values' do
      with_env(FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS: '30', FURSTODON_STANDING_THRESHOLDS: '2, 4, 8', FURSTODON_STANDING_WEIGHTS: 'none:0, silence:5') do
        expect(described_class.default_expiry_days).to eq 30
        expect(described_class.thresholds).to eq [2, 4, 8]
        expect(described_class.weights).to include('none' => 0, 'silence' => 5, 'suspend' => 5, 'delete_statuses' => 2)
      end
    end

    it 'falls back to the defaults and warns on invalid values' do
      allow(Rails.logger).to receive(:warn)

      with_env(FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS: '-1', FURSTODON_STANDING_THRESHOLDS: '3,3,6', FURSTODON_STANDING_WEIGHTS: 'banana:2') do
        expect(described_class.default_expiry_days).to eq 90
        expect(described_class.thresholds).to eq [1, 3, 6]
        expect(described_class.weights).to eq described_class::DEFAULT_WEIGHTS
      end
      with_env(FURSTODON_STANDING_THRESHOLDS: '1,x,6', FURSTODON_STANDING_WEIGHTS: 'silence:-3') do
        expect(described_class.thresholds).to eq [1, 3, 6]
        expect(described_class.weights).to eq described_class::DEFAULT_WEIGHTS
      end

      expect(Rails.logger).to have_received(:warn).at_least(4).times
    end
  end

  describe '.expires_at_for' do
    let(:now) { Time.utc(2026, 12, 9, 12) }

    it 'returns nil when the feature is off' do
      with_env(FURSTODON_STANDING_ENABLED: 'false') do
        expect(described_class.expires_at_for('30', from: now)).to be_nil
      end
    end

    it 'turns a choice into a time when the feature is on' do
      with_env(FURSTODON_STANDING_ENABLED: 'admins', FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS: nil) do
        expect(described_class.expires_at_for('', from: now)).to eq now + 90.days
        expect(described_class.expires_at_for(nil, from: now)).to eq now + 90.days
        expect(described_class.expires_at_for('30', from: now)).to eq now + 30.days
        expect(described_class.expires_at_for('never', from: now)).to be_nil
      end
    end

    it 'gives no expiry by default when the default is 0' do
      with_env(FURSTODON_STANDING_ENABLED: 'true', FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS: '0') do
        expect(described_class.expires_at_for(nil, from: now)).to be_nil
      end
    end
  end

  describe '.valid_expiry_choice?' do
    it 'accepts blank, never and day counts in range' do
      expect(described_class.valid_expiry_choice?(nil)).to be true
      expect(described_class.valid_expiry_choice?('never')).to be true
      expect(described_class.valid_expiry_choice?('365')).to be true
    end

    it 'rejects anything else' do
      expect(described_class.valid_expiry_choice?('0')).to be false
      expect(described_class.valid_expiry_choice?('99999')).to be false
      expect(described_class.valid_expiry_choice?('soon')).to be false
    end
  end
end
