# frozen_string_literal: true

# Furstodon: kill switch for stories, read from FURSTODON_STORIES_ENABLED.
#
#   false  (default, also for unset or unknown values): stories are off; the
#          API answers 404 and nothing is rendered
#   admins only signed-in accounts whose role can manage server settings may
#          post AND view stories; everyone else gets 404 everywhere. Unlike
#          commissions this also covers viewing, because stories are served
#          by their own endpoints and never embedded in shared JSON
#   true   every signed-in account
#
# Stories never federate. Expired and reported media is purged by
# Furstodon::StoriesCleanupWorker whatever the mode, so turning the switch off
# never leaves media behind.
module StoriesFeature
  MODES = %w(false admins true).freeze

  module_function

  def mode
    value = ENV.fetch('FURSTODON_STORIES_ENABLED', 'false').to_s.strip.downcase
    MODES.include?(value) ? value : 'false'
  end

  # Whether stories exist at all for anyone
  def enabled?
    mode != 'false'
  end

  # Whether this user may view and post stories
  # @param user [User, nil]
  def usable_by?(user)
    case mode
    when 'true'
      user.present?
    when 'admins'
      LocalEventsFeature.admin?(user)
    else
      false
    end
  end
end
