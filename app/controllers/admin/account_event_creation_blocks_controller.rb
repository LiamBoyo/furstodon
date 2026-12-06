# frozen_string_literal: true

# Furstodon: bar a local account from creating local events, or lift the bar.
# Events the account already created are not touched.
module Admin
  class AccountEventCreationBlocksController < BaseController
    include LocalEventsFeatureConcern

    before_action :set_account

    def create
      authorize @account, :manage_event_creation_block?

      block = LocalEventCreationBlock.find_or_initialize_by(account: @account)

      if block.persisted?
        redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.event_creation_block.blocked_msg')
      elsif block.update(created_by_account: current_account, reason: params.dig(:local_event_creation_block, :reason).to_s)
        log_action :block_event_creation, @account
        redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.event_creation_block.blocked_msg')
      else
        redirect_to admin_account_path(@account.id), alert: block.errors.full_messages.to_sentence
      end
    end

    def destroy
      authorize @account, :manage_event_creation_block?

      block = @account.local_event_creation_block

      if block.present?
        block.destroy!
        log_action :unblock_event_creation, @account
      end

      redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.event_creation_block.unblocked_msg')
    end

    private

    def set_account
      @account = Account.find(params[:account_id])
    end
  end
end
