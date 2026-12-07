# frozen_string_literal: true

# Furstodon: reset the commission status of a local account (hidden, no note,
# no link). The old values are written to the audit log.
module Admin
  class AccountCommissionsController < BaseController
    before_action :set_account

    def destroy
      authorize @account, :reset_commission?

      if commission_set?
        old_values = {
          'status' => @account.commission_status || 'hidden',
          'note' => @account.commission_note,
          'url' => @account.commission_url,
        }

        @account.clear_commission!
        log_action :reset_commission, @account, recorded_changes: old_values, recorded_changes_format: 'furstodon_commission_1.0'
      end

      redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.commission.reset_msg')
    end

    private

    def set_account
      @account = Account.find(params[:account_id])
    end

    def commission_set?
      @account.commission_status.present? || @account.commission_note.present? || @account.commission_url.present?
    end
  end
end
