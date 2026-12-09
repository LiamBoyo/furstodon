# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StandingExpiryBackfill do
  let(:account) { Fabricate(:account) }
  let(:moderator) { Fabricate(:moderator_user).account }

  let!(:old_strike) { Fabricate(:account_warning, target_account: account, created_at: 200.days.ago) }
  let!(:recent_strike) { Fabricate(:account_warning, target_account: account, created_at: 10.days.ago) }
  let!(:overruled_strike) { Fabricate(:account_warning, target_account: account, created_at: 10.days.ago, overruled_at: 1.day.ago) }
  let!(:revoked_strike) { Fabricate(:account_warning, target_account: account, created_at: 10.days.ago, revoked_at: 1.day.ago, revocation_reason: 'Mistake') }
  let!(:with_expiry) { Fabricate(:account_warning, target_account: account, created_at: 10.days.ago, expires_at: 5.days.from_now) }
  let!(:explicitly_never) do
    Fabricate(:account_warning, target_account: account, created_at: 1.day.ago).tap do |strike|
      Admin::ActionLog.create!(account: moderator, action: :set_expiry, target: strike, recorded_changes: { 'choice' => 'never', 'expires_at' => nil })
    end
  end

  it 'rejects a day count out of range' do
    expect { described_class.new(days: 0) }.to raise_error(ArgumentError)
    expect { described_class.new(days: 99_999) }.to raise_error(ArgumentError)
  end

  it 'only counts in a preview' do
    result = described_class.new(days: 90).preview

    expect(result).to have_attributes(total: 2, expired: 1, active: 1)
    expect(old_strike.reload.expires_at).to be_nil
  end

  it 'sets created_at + days on legacy strikes only' do
    result = described_class.new(days: 90).apply!

    expect(result).to have_attributes(total: 2, expired: 1, active: 1)
    expect(old_strike.reload.expires_at).to be_within(1.second).of(old_strike.created_at + 90.days)
    expect(old_strike).to be_expired
    expect(recent_strike.reload.expires_at).to be_within(1.second).of(recent_strike.created_at + 90.days)
    expect(recent_strike).to_not be_expired

    expect(overruled_strike.reload.expires_at).to be_nil
    expect(revoked_strike.reload.expires_at).to be_nil
    expect(explicitly_never.reload.expires_at).to be_nil
    expect(with_expiry.reload.expires_at).to be_within(1.second).of(5.days.from_now)
  end

  it 'can be limited to strikes created before a time' do
    result = described_class.new(days: 90, before: 100.days.ago).apply!

    expect(result.total).to eq 1
    expect(old_strike.reload.expires_at).to be_present
    expect(recent_strike.reload.expires_at).to be_nil
  end
end
