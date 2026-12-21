# frozen_string_literal: true

# Furstodon: admin-only changes to a strike's account standing: change its
# expiry, expire it now, or revoke it with a reason. Each change is logged.
# None of them lifts a limit or suspension in force; admins do that with the
# existing account actions. 404 unless FURSTODON_STANDING_ENABLED is on.
module Admin
  class AccountStrikesController < BaseController
    NEVER = StandingFeature::NEVER

    before_action :require_standing_feature!
    before_action :set_strike

    def expiry
      authorize [:standing, @strike], :update_expiry?

      expires_at = requested_expires_at
      return redirect_to_standing(alert: I18n.t('standing.admin.invalid_expiry')) if expires_at == :invalid

      change_expiry!(expires_at, 'change')
      redirect_to_standing(notice: I18n.t('standing.admin.expiry_updated'))
    end

    def expire_now
      authorize [:standing, @strike], :update_expiry?

      change_expiry!(Time.now.utc, 'expire_now')
      redirect_to_standing(notice: I18n.t('standing.admin.expired_now'))
    end

    def revoke
      authorize [:standing, @strike], :revoke?

      reason = params[:reason].to_s.strip
      return redirect_to_standing(alert: I18n.t('standing.admin.reason_required')) if reason.empty? || reason.length > AccountWarning::Revocation::REASON_LENGTH_LIMIT

      @strike.revoke!(by: current_account, reason: reason)
      log_action :revoke, @strike, recorded_changes: strike_details.merge('reason' => reason), recorded_changes_format: 'furstodon_strike_revoke_1.0'

      redirect_to_standing(notice: I18n.t('standing.admin.revoked'))
    end

    private

    def require_standing_feature!
      not_found unless StandingFeature.enabled?
    end

    def set_strike
      @account = Account.find(params[:account_id])
      @strike = @account.strikes.find(params[:id])
    end

    # @return [Time, nil, :invalid] nil means it never expires
    def requested_expires_at
      value = params[:expires_on].to_s.strip
      return nil if value == NEVER

      date = Date.iso8601(value)
      today = Time.now.utc.to_date
      return :invalid unless date > today && date <= today + StandingFeature::MAX_EXPIRY_DAYS

      Time.utc(date.year, date.month, date.day)
    rescue Date::Error
      :invalid
    end

    def change_expiry!(expires_at, mode)
      previous = @strike.expires_at
      @strike.update!(expires_at: expires_at)

      log_action :update_expiry, @strike,
                 recorded_changes: strike_details.merge('mode' => mode, 'from' => previous&.iso8601, 'to' => expires_at&.iso8601),
                 recorded_changes_format: 'furstodon_strike_expiry_update_1.0'
    end

    def strike_details
      { 'strike_id' => @strike.id.to_s, 'strike_action' => @strike.action, 'issued_at' => @strike.created_at.iso8601 }
    end

    def redirect_to_standing(**flash)
      redirect_to admin_account_standing_path(@account.id), **flash
    end
  end
end
