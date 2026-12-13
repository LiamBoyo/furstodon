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

  # Whether stories exist at all for anyone. Fails closed when the private
  # media storage is not set up (see StoriesStorage.configured?).
  def enabled?
    return false if mode == 'false'
    return true if StoriesStorage.configured?

    warn_unconfigured_storage
    false
  end

  # Whether this user may view and post stories
  # @param user [User, nil]
  def usable_by?(user)
    return false unless enabled?

    case mode
    when 'true'
      user.present?
    when 'admins'
      LocalEventsFeature.admin?(user)
    else
      false
    end
  end

  def warn_unconfigured_storage
    return if @warned_unconfigured_storage

    @warned_unconfigured_storage = true
    Rails.logger.warn('FURSTODON_STORIES_ENABLED is set, but the private stories storage is not configured (FURSTODON_STORIES_S3_BUCKET); stories stay off')
  end
end
