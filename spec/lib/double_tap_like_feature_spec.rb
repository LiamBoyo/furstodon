# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DoubleTapLikeFeature do
  def with_value(value, &block)
    ClimateControl.modify(FURSTODON_DOUBLE_TAP_LIKE_ENABLED: value, &block)
  end

  describe '.enabled?' do
    it 'is off when unset' do
      with_value(nil) { expect(described_class.enabled?).to be false }
    end

    it 'is off for false and unknown values' do
      with_value('false') { expect(described_class.enabled?).to be false }
      with_value('yes') { expect(described_class.enabled?).to be false }
      with_value('') { expect(described_class.enabled?).to be false }
    end

    it 'is on for true regardless of case and spacing' do
      with_value('true') { expect(described_class.enabled?).to be true }
      with_value(' TRUE ') { expect(described_class.enabled?).to be true }
    end
  end
end
