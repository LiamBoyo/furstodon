# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AccountStanding do
  subject(:standing) { described_class.new(account) }

  let(:user) { Fabricate(:user) }
  let(:account) { user.account }

  def strike!(action, **attributes)
    Fabricate(:account_warning, target_account: account, action: action, **attributes)
  end

  around do |example|
    ClimateControl.modify(FURSTODON_STANDING_THRESHOLDS: nil, FURSTODON_STANDING_WEIGHTS: nil) { example.run }
  end

  it 'is good without strikes' do
    expect(standing.level).to eq 'good'
    expect(standing.points).to eq 0
    expect(standing.level_index).to eq 0
  end

  it 'is warned after a plain warning' do
    strike!(:none)

    expect(standing.points).to eq 1
    expect(standing.level).to eq 'warned'
  end

  it 'is limited after two post removals' do
    2.times { strike!(:delete_statuses) }

    expect(standing.points).to eq 4
    expect(standing.level).to eq 'limited'
  end

  it 'is at risk after two limits' do
    2.times { strike!(:silence) }

    expect(standing.points).to eq 6
    expect(standing.level).to eq 'at_risk'
  end

  it 'ignores expired, overruled and revoked strikes' do
    active = strike!(:none, expires_at: 1.day.from_now)
    expired = strike!(:suspend, expires_at: 1.day.ago)
    overruled = strike!(:silence, overruled_at: 1.hour.ago)
    revoked = strike!(:silence, revoked_at: 1.hour.ago, revocation_reason: 'Mistake')

    expect(standing.points).to eq 1
    expect(standing.level).to eq 'warned'
    expect(standing.active_strikes).to eq [active]
    expect(standing.inactive_strikes).to contain_exactly(expired, overruled, revoked)
  end

  it 'is at least limited while the account is limited' do
    account.silence!

    expect(standing.level).to eq 'limited'

    3.times { strike!(:delete_statuses) }
    expect(described_class.new(account).level).to eq 'at_risk'
  end

  it 'is suspended while the account is suspended, whatever its strikes' do
    account.suspend!

    expect(standing.level).to eq 'suspended'
    expect(standing.level_index).to eq 4
  end

  it 'is suspended while the login is disabled' do
    user.disable!

    expect(standing.level).to eq 'suspended'
  end

  it 'uses the configured weights and thresholds' do
    strike!(:none)
    strike!(:none)

    ClimateControl.modify(FURSTODON_STANDING_WEIGHTS: 'none:2', FURSTODON_STANDING_THRESHOLDS: '2,4,10') do
      expect(described_class.new(account).level).to eq 'limited'
    end
  end
end
