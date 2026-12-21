# frozen_string_literal: true

# Furstodon: the current account's commission status.
#
#   PUT { status, note, url }   status is open, closed or hidden; note and
#                               url are optional
#   DELETE                      back to hidden, note and link removed
#
# Deliberately not part of /api/v1/profile, whose update federates an
# ActivityPub Update: the status is local only.
class Api::V1::CommissionsController < Api::BaseController
  before_action -> { doorkeeper_authorize! :read, :'read:accounts' }, only: :show
  before_action -> { doorkeeper_authorize! :write, :'write:accounts' }, only: [:update, :destroy]
  before_action :require_user!
  before_action :require_commissions_feature!
  # Setting needs the feature for this user (see CommissionsFeature,
  # "admins"); looking at or clearing a status set earlier does not.
  before_action :require_settable!, only: :update

  def show
    render json: serialized_commission
  end

  def update
    form = Form::CommissionSettings.new(params.permit(:status, :note, :url).to_h)

    if form.save(current_account)
      render json: serialized_commission
    else
      render json: { error: form.errors.map(&:message).join(' '), details: form.errors.to_hash }, status: 422
    end
  end

  def destroy
    current_account.clear_commission!

    render json: serialized_commission
  end

  private

  # The stored values, also while hidden, so the settings form keeps them
  def serialized_commission
    account = current_account

    {
      commission: {
        status: account.commission_status || 'hidden',
        note: account.commission_note,
        url: account.commission_url,
      },
      can_set: CommissionsFeature.settable_by?(current_user),
      note_length_limit: Account::Commission::NOTE_LENGTH_LIMIT,
      url_length_limit: Account::Commission::URL_LENGTH_LIMIT,
    }
  end

  def require_commissions_feature!
    raise ActiveRecord::RecordNotFound unless CommissionsFeature.enabled?
  end

  def require_settable!
    raise ActiveRecord::RecordNotFound unless CommissionsFeature.settable_by?(current_user)
  end
end
