# frozen_string_literal: true

# Furstodon: the current account's local-only event settings. Deliberately not
# part of /api/v1/profile, whose update federates an ActivityPub Update.
class Api::V1::LocalEvents::ProfileSettingsController < Api::BaseController
  include LocalEventsFeatureConcern

  before_action -> { doorkeeper_authorize! :read, :'read:accounts' }, only: :show
  before_action -> { doorkeeper_authorize! :write, :'write:accounts' }, only: :update
  before_action :require_user!

  def show
    render json: serialized_settings
  end

  def update
    if params.key?(:show_on_profile)
      # Skip validations on purpose, so an unrelated invalid field on an old
      # account cannot block changing this setting.
      current_account.update_attribute(:show_local_events, truthy_param?(:show_on_profile))
    end

    render json: serialized_settings
  end

  private

  def serialized_settings
    { show_on_profile: current_account.show_local_events? }
  end
end
