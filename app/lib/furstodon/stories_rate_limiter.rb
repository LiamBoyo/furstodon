# frozen_string_literal: true

# Furstodon: Redis rate limits for stories, on top of the upstream
# RateLimiter (same keys, fixed windows aligned to the epoch, same headers).
# Its families are a frozen constant, so this subclass brings its own
# instead of changing upstream code.
#
#   FURSTODON_STORIES_DAILY_LIMIT   stories per 24 hours (default 10); the
#                                   window resets at 00:00 UTC
#   FURSTODON_STORIES_REPORT_LIMIT  story reports per hour (default 20)
#
# record! is atomic here: INCR first, then compare, so two parallel uploads
# at limit - 1 cannot both pass (the upstream GET-then-INCR can let one
# through). Call record! BEFORE the expensive work and rollback! when it
# fails.
module Furstodon
  class StoriesRateLimiter < RateLimiter
    DEFAULT_STORIES_LIMIT = 10
    DEFAULT_REPORTS_LIMIT = 20

    def self.families
      {
        stories: { limit: env_limit('FURSTODON_STORIES_DAILY_LIMIT', DEFAULT_STORIES_LIMIT), period: 24.hours },
        story_reports: { limit: env_limit('FURSTODON_STORIES_REPORT_LIMIT', DEFAULT_REPORTS_LIMIT), period: 1.hour },
      }
    end

    def self.env_limit(name, default)
      value = Integer(ENV.fetch(name, ''), exception: false)
      value.present? && value.positive? ? value : default
    end

    def initialize(by, options = {}) # rubocop:disable Lint/MissingSuper
      @by     = by
      @family = options.fetch(:family)
      @limit  = self.class.families.fetch(@family)[:limit]
      @period = self.class.families.fetch(@family)[:period].to_i
    end

    def record!
      count = redis.incr(key)
      redis.expire(key, (@period - (last_epoch_time % @period) + 1).to_i) if count == 1

      return unless count > @limit

      redis.decr(key)
      raise Mastodon::RateLimitExceededError
    end

    def remaining
      [@limit - (redis.get(key) || 0).to_i, 0].max
    end

    def to_headers(now = Time.now.utc)
      super.merge('X-RateLimit-Remaining' => remaining.to_s)
    end
  end
end
