# frozen_string_literal: true

# Furstodon: edit the display name and bio of a local account from the admin
# panel. The change is saved the same way as the owner's own edit
# (UpdateAccountService) and federated with an ActivityPub Update.
module Admin
  class AccountProfilesController < BaseController
    REASON_LENGTH_LIMIT = 500
    EDITABLE_ATTRIBUTES = %w(display_name note).freeze

    before_action :require_admin_profile_edit_feature!
    before_action :set_account

    def update
      authorize @account, :update_profile?

      changes = requested_changes

      if changes.empty?
        redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.profile_edit.unchanged')
      elsif UpdateAccountService.new.call(@account, changes.transform_values(&:last))
        ActivityPub::UpdateDistributionWorker.perform_in(ActivityPub::UpdateDistributionWorker::DEBOUNCE_DELAY, @account.id)
        log_action :update_profile, @account, recorded_changes: changes.merge('reason' => reason_param), recorded_changes_format: 'furstodon_profile_1.0'
        redirect_to admin_account_path(@account.id), notice: I18n.t('admin.accounts.profile_edit.updated')
      else
        redirect_to admin_account_path(@account.id), alert: @account.errors.full_messages.to_sentence
      end
    end

    private

    def set_account
      @account = Account.find(params[:account_id])
    end

    # @return [Hash{String => Array(String, String)}] attribute => [old, new], changed attributes only
    def requested_changes
      EDITABLE_ATTRIBUTES.each_with_object({}) do |attribute, changes|
        next unless profile_params.key?(attribute)

        old_value = @account.public_send(attribute).to_s
        # Browsers submit textarea line breaks as CRLF
        new_value = profile_params[attribute].to_s.gsub("\r\n", "\n")

        changes[attribute] = [old_value, new_value] unless old_value == new_value
      end
    end

    def reason_param
      profile_params[:reason].to_s.strip[0, REASON_LENGTH_LIMIT].presence
    end

    def profile_params
      @profile_params ||= params.fetch(:account_profile, {}).permit(:display_name, :note, :reason)
    end

    def require_admin_profile_edit_feature!
      raise ActiveRecord::RecordNotFound unless AdminProfileEditFeature.enabled?
    end
  end
end
