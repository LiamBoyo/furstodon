# frozen_string_literal: true

# Furstodon: answer 404 everywhere local events are switched off for the
# current user (see LocalEventsFeature).
module LocalEventsFeatureConcern
  extend ActiveSupport::Concern

  included do
    prepend_before_action :require_local_events_feature!
  end

  private

  def require_local_events_feature!
    raise ActiveRecord::RecordNotFound unless LocalEventsFeature.enabled_for?(current_user)
  end
end
