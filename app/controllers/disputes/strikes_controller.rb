# frozen_string_literal: true

class Disputes::StrikesController < Disputes::BaseController
  before_action :set_strike, only: [:show]

  def index
    # Furstodon: the account standing page, see StandingFeature
    return render 'disputes/standing/index', locals: { standing: AccountStanding.new(current_account) } if StandingFeature.visible_to?(current_user)

    @strikes = current_account.strikes.latest
  end

  def show
    authorize @strike, :show?

    @appeal = @strike.appeal || @strike.build_appeal
  end

  private

  def set_strike
    @strike = AccountWarning.find(params[:id])
  end
end
