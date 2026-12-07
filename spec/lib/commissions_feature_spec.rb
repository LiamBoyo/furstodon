# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CommissionsFeature do
  def with_value(value, &block)
    ClimateControl.modify(FURSTODON_COMMISSIONS_ENABLED: value, &block)
  end

  let(:admin) { Fabricate(:admin_user) }
  let(:user) { Fabricate(:user) }

  it 'is off when unset or set to an unknown value' do
    with_value(nil) { expect(described_class.mode).to eq 'false' }
    with_value('maybe') { expect(described_class.mode).to eq 'false' }
    with_value(nil) do
      expect(described_class.enabled?).to be false
      expect(described_class.settable_by?(admin)).to be false
    end
  end

  it 'shows statuses to everyone but lets only admins set them in admins mode' do
    with_value(' Admins ') do
      expect(described_class.enabled?).to be true
      expect(described_class.settable_by?(admin)).to be true
      expect(described_class.settable_by?(user)).to be false
      expect(described_class.settable_by?(nil)).to be false
    end
  end

  it 'lets every signed-in user set a status when true' do
    with_value('true') do
      expect(described_class.settable_by?(user)).to be true
      expect(described_class.settable_by?(nil)).to be false
    end
  end
end
