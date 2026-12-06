# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin Account Event Creation Blocks' do
  include_context 'with local events enabled'

  let(:account) { Fabricate(:user).account }

  context 'when signed in as an admin' do
    before { sign_in Fabricate(:admin_user) }

    it 'bars the account with a reason and logs it' do
      expect { post admin_account_event_creation_block_path(account.id), params: { local_event_creation_block: { reason: 'Spam events' } } }
        .to change { account.reload.local_event_creation_block.present? }.from(false).to(true)
        .and change(Admin::ActionLog.where(action: 'block_event_creation', target: account), :count).by(1)

      expect(response).to redirect_to(admin_account_path(account.id))
      expect(account.local_event_creation_block.reason).to eq 'Spam events'
      expect(LocalEventPolicy.new(account, LocalEvent)).to_not be_create
    end

    it 'keeps the existing events of a barred account' do
      event = Fabricate(:local_event, account: account)

      post admin_account_event_creation_block_path(account.id)

      expect(LocalEvent.where(id: event.id)).to exist
    end

    it 'lifts the bar and logs it' do
      Fabricate(:local_event_creation_block, account: account)

      expect { delete admin_account_event_creation_block_path(account.id) }
        .to change { LocalEventCreationBlock.where(account: account).exists? }.from(true).to(false)
        .and change(Admin::ActionLog.where(action: 'unblock_event_creation', target: account), :count).by(1)
    end

    it 'shows the form on the account page' do
      get admin_account_path(account.id)

      expect(response).to have_http_status(200)
      expect(response.body).to include(admin_account_event_creation_block_path(account.id))
    end

    it 'refuses remote accounts' do
      remote = Fabricate(:account, domain: 'example.com')

      post admin_account_event_creation_block_path(remote.id)

      expect(response).to have_http_status(403)
      expect(LocalEventCreationBlock.where(account: remote)).to_not exist
    end
  end

  context 'when signed in as a regular user' do
    before { sign_in Fabricate(:user) }

    it 'is forbidden' do
      post admin_account_event_creation_block_path(account.id)

      expect(response).to have_http_status(403)
      expect(LocalEventCreationBlock.where(account: account)).to_not exist
    end
  end

  context 'when FURSTODON_EVENTS_ENABLED is false' do
    include_context 'with local events enabled', mode: 'false'

    before { sign_in Fabricate(:admin_user) }

    it 'answers 404 and hides the form' do
      post admin_account_event_creation_block_path(account.id)
      expect(response).to have_http_status(404)

      get admin_account_path(account.id)
      expect(response.body).to_not include(admin_account_event_creation_block_path(account.id))
    end
  end
end
