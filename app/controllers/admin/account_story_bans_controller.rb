# frozen_string_literal: true

# Furstodon: lifts an account's stories ban. Admins only (manage_settings);
# a ban never ends by itself, not even with an approved appeal.
module Admin
  class AccountStoryBansController < BaseController
    def destroy
      account = Account.find(params[:account_id])
      authorize account, :lift_story_ban?

      ::Furstodon::StoryModerationService.new(current_account).unban!(account) if account.stories_banned_at.present?

      redirect_to admin_account_path(account.id), notice: I18n.t('furstodon.stories.admin.unbanned_msg')
    end
  end
end
