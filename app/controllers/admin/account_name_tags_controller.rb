# frozen_string_literal: true

# Furstodon: remove the name tag of a local account. The removed tag is
# written to the audit log.
module Admin
  class AccountNameTagsController < BaseController
    before_action :set_account

    def destroy
      authorize @account, :remove_name_tag?

      if @account.name_tag_text.present?
        removed = {
          'text' => @account.name_tag_text,
          'event_slug' => @account.name_tag_event_slug,
          'local_event_id' => @account.name_tag_local_event_id&.to_s,
        }

        @account.clear_name_tag!
        log_action :remove_name_tag, @account, recorded_changes: removed, recorded_changes_format: 'furstodon_name_tag_1.0'
      end

      redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.name_tag.removed_msg')
    end

    private

    def set_account
      @account = Account.find(params[:account_id])
    end
  end
end
