# frozen_string_literal: true

module Admin
  class AccountBadgesController < BaseController
    before_action :set_account

    def update
      authorize @account, :update_badge?

      level = params.dig(:account, :badge_level).to_s

      if Account.badge_levels.key?(level)
        if @account.badge_level != level
          # Skip validations on purpose, so an unrelated invalid field on an
          # old account cannot block changing the badge.
          @account.update_attribute(:badge_level, level) # rubocop:disable Rails/SkipsModelValidations
          log_action :update_badge, @account
        end

        redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.badge.updated')
      else
        redirect_to admin_account_path(@account.id), alert: I18n.t('admin.accounts.badge.invalid')
      end
    end

    private

    def set_account
      @account = Account.find(params[:account_id])
    end
  end
end
