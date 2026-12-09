# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::StrikeExpiry do
  let(:moderator) { Fabricate(:moderator_user).account }
  let(:target_account) { Fabricate(:account) }
  let(:now) { Time.now.utc.change(usec: 0) }

  def with_mode(mode, &block)
    ClimateControl.modify(FURSTODON_STANDING_ENABLED: mode, FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS: nil, &block)
  end

  def warn!(**attributes)
    travel_to(now) do
      Admin::AccountAction.new(type: 'none', current_account: moderator, target_account: target_account, text: 'Please stop', send_email_notification: false, **attributes).save!
    end
    target_account.strikes.latest.first
  end

  def expiry_logs
    Admin::ActionLog.where(action: 'set_expiry', target_type: 'AccountWarning')
  end

  context 'when the feature is off' do
    it 'issues strikes without an expiry and logs nothing about it' do
      strike = with_mode('false') { warn!(expires_in_days: '30') }

      expect(strike.expires_at).to be_nil
      expect(expiry_logs).to be_empty
    end

    it 'does not validate the choice' do
      with_mode('false') do
        expect(Admin::AccountAction.new(type: 'none', current_account: moderator, target_account: target_account, expires_in_days: 'soon')).to be_valid
      end
    end
  end

  context 'when the feature is on' do
    it 'gives the default expiry when no choice is made' do
      strike = with_mode('admins') { warn! }

      expect(strike.expires_at).to eq now + 90.days
      expect(expiry_logs.sole).to have_attributes(
        account: moderator,
        target: strike,
        recorded_changes_format: 'furstodon_strike_expiry_1.0',
        recorded_changes: { 'choice' => 'default', 'expires_at' => (now + 90.days).iso8601 }
      )
    end

    it 'uses the chosen number of days' do
      strike = with_mode('true') { warn!(expires_in_days: '30') }

      expect(strike.expires_at).to eq now + 30.days
      expect(expiry_logs.sole.recorded_changes['choice']).to eq '30'
    end

    it 'gives no expiry for never, and logs it' do
      strike = with_mode('true') { warn!(expires_in_days: 'never') }

      expect(strike.expires_at).to be_nil
      expect(expiry_logs.sole.recorded_changes).to eq('choice' => 'never', 'expires_at' => nil)
    end

    it 'rejects an invalid choice without acting' do
      with_mode('true') do
        expect { warn!(expires_in_days: '0') }.to raise_error(ActiveRecord::RecordInvalid)
      end

      expect(target_account.strikes).to be_empty
    end

    it 'leaves the moderation itself unchanged' do
      with_mode('true') do
        Admin::AccountAction.new(type: 'silence', current_account: moderator, target_account: target_account, expires_in_days: '30', send_email_notification: false).save!
      end

      expect(target_account.reload).to be_silenced
      expect(target_account.strikes.sole).to have_attributes(action: 'silence')
      expect(Admin::ActionLog.where(action: 'silence', target: target_account)).to exist
    end

    it 'sets the expiry on strikes from report moderation actions too' do
      status = Fabricate(:status, account: target_account)
      report = Fabricate(:report, target_account: target_account, status_ids: [status.id])

      with_mode('true') do
        travel_to(now) do
          Admin::ModerationAction.new(type: 'mark_as_sensitive', current_account: moderator, report_id: report.id, expires_in_days: '180', send_email_notification: false).save!
        end
      end

      expect(target_account.strikes.sole).to have_attributes(action: 'mark_statuses_as_sensitive', expires_at: now + 180.days)
    end

    it 'gives strikes from bulk suspensions the default expiry' do
      with_mode('true') do
        travel_to(now) do
          Form::AccountBatch.new(current_account: moderator, account_ids: [target_account.id], action: 'suspend').save
        end
      end

      expect(target_account.strikes.sole).to have_attributes(action: 'suspend', expires_at: now + 90.days)
    end
  end
end
