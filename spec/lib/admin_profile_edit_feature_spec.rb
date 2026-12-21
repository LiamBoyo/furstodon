# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AdminProfileEditFeature do
  def with_value(value, &block)
    ClimateControl.modify(FURSTODON_ADMIN_PROFILE_EDIT_ENABLED: value, &block)
  end

  it 'is off when unset or set to anything but true' do
    with_value(nil) { expect(described_class.enabled?).to be false }
    with_value('false') { expect(described_class.enabled?).to be false }
    with_value('admins') { expect(described_class.enabled?).to be false }
  end

  it 'is on for true regardless of case and spacing' do
    with_value(' TRUE ') { expect(described_class.enabled?).to be true }
  end
end
