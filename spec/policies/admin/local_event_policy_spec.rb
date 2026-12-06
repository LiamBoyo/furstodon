# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::LocalEventPolicy do
  let(:policy) { described_class }
  let(:event) { Fabricate(:local_event) }

  permissions :index?, :show?, :hide?, :destroy? do
    it 'permits moderators and admins' do
      expect(policy).to permit(Fabricate(:moderator_user).account, event)
      expect(policy).to permit(Fabricate(:admin_user).account, event)
    end

    it 'denies other users' do
      expect(policy).to_not permit(Fabricate(:user).account, event)
      expect(policy).to_not permit(nil, event)
    end
  end
end
