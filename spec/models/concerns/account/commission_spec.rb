# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Account::Commission do
  let(:account) { Fabricate(:account) }

  describe '.normalize_commission_note' do
    it 'turns control and bidirectional characters into spaces and collapses whitespace' do
      expect(Account.normalize_commission_note("  Open‮for\n\tsketches\u0007 now  ")).to eq 'Open for sketches now'
    end

    it 'turns blank text into nil' do
      expect(Account.normalize_commission_note(" \n‎ ")).to be_nil
      expect(Account.normalize_commission_note(nil)).to be_nil
    end
  end

  describe '#set_commission! and #clear_commission!' do
    it 'stores the status as an enum, nil meaning hidden' do
      account.set_commission!(status: 'open', note: 'Sketches', url: 'https://example.com/tos')

      account.reload
      expect(account.commission_open?).to be true
      expect(account.commission_visible?).to be true
      expect(account.read_attribute_before_type_cast(:commission_status)).to eq 1

      account.clear_commission!
      expect(account.reload).to have_attributes(commission_status: nil, commission_note: nil, commission_url: nil, commission_visible?: false)
    end

    it 'does not run validations or touch other columns' do
      account.update_column(:display_name, 'x' * 200)

      expect { account.set_commission!(status: 'closed', note: nil, url: nil) }.to_not raise_error
      expect(account.reload.commission_closed?).to be true
    end
  end

  describe '#commission_safe_url' do
    it 'returns http(s) links only' do
      account.commission_url = 'https://example.com'
      expect(account.commission_safe_url).to eq 'https://example.com'

      account.commission_url = 'javascript:alert(1)'
      expect(account.commission_safe_url).to be_nil
    end
  end

  it 'does not clash with existing account methods' do
    expect(Account.instance_methods).to include(:commission_open?, :commission_closed?)
    expect(Account.defined_enums.keys).to include('commission_status', 'badge_level')
  end
end
