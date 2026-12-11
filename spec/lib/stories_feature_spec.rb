# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StoriesFeature do
  def with_value(value, &block)
    ClimateControl.modify(FURSTODON_STORIES_ENABLED: value, &block)
  end

  let(:admin) { Fabricate(:admin_user) }
  let(:user) { Fabricate(:user) }

  it 'is off when unset or set to an unknown value' do
    with_value(nil) { expect(described_class.mode).to eq 'false' }
    with_value('maybe') { expect(described_class.mode).to eq 'false' }
    with_value(nil) do
      expect(described_class.enabled?).to be false
      expect(described_class.usable_by?(admin)).to be false
      expect(described_class.usable_by?(user)).to be false
    end
  end

  it 'lets only admins use stories in admins mode' do
    with_value(' Admins ') do
      expect(described_class.enabled?).to be true
      expect(described_class.usable_by?(admin)).to be true
      expect(described_class.usable_by?(user)).to be false
      expect(described_class.usable_by?(nil)).to be false
    end
  end

  it 'lets every signed-in user use stories when true' do
    with_value('true') do
      expect(described_class.usable_by?(user)).to be true
      expect(described_class.usable_by?(nil)).to be false
    end
  end
end
