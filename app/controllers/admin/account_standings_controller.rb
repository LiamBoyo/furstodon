# frozen_string_literal: true

# Furstodon: the account standing of an account for staff. Moderators may
# read it; changing a strike's standing is in AccountStrikesController and
# only for admins. 404 unless FURSTODON_STANDING_ENABLED is admins or true.
module Admin
  class AccountStandingsController < BaseController
    before_action :require_standing_feature!
    before_action :set_account

    def show
      authorize @account, :show?

      @standing = AccountStanding.new(@account)
    end

    private

    def require_standing_feature!
      not_found unless StandingFeature.enabled?
    end

    def set_account
      @account = Account.find(params[:account_id])
    end
  end
end
