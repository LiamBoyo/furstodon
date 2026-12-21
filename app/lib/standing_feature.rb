# frozen_string_literal: true

# Furstodon: kill switch and settings for the account standing page (a level
# ladder built from active, unexpired moderation strikes), read from
# FURSTODON_STANDING_ENABLED. Nothing of it federates or reaches the API.
#
#   false  (default, also for unset or unknown values): the upstream strikes
#          page is shown, moderators get no expiry field and strikes are
#          issued without an expiry
#   admins moderators set expiries, but only accounts whose role can manage
#          server settings see the new page
#   true   every account sees the new page
#
# Further settings, each falling back to its default when unset or invalid:
#
#   FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS  days until a new strike expires,
#                                           0 for no expiry (default 90)
#   FURSTODON_STANDING_THRESHOLDS           points for warned, limited and
#                                           at risk, ascending (default 1,3,6)
#   FURSTODON_STANDING_WEIGHTS              points per strike action, e.g.
#                                           "none:1,silence:3"; actions left
#                                           out keep their default weight
module StandingFeature
  MODES = %w(false admins true).freeze

  # From best to worst. `suspended` is only reached by an actual suspension
  # or a disabled login, never by points.
  LEVELS = %w(good warned limited at_risk suspended).freeze

  DEFAULT_EXPIRY_DAYS = 90
  MAX_EXPIRY_DAYS = 3650
  EXPIRY_CHOICES = [30, 90, 180, 365].freeze
  NEVER = 'never'

  DEFAULT_THRESHOLDS = [1, 3, 6].freeze

  DEFAULT_WEIGHTS = {
    'none' => 1,
    'mark_statuses_as_sensitive' => 1,
    'delete_statuses' => 2,
    'sensitive' => 2,
    'silence' => 3,
    'disable' => 4,
    'suspend' => 5,
  }.freeze

  module_function

  def mode
    value = ENV.fetch('FURSTODON_STANDING_ENABLED', 'false').to_s.strip.downcase
    MODES.include?(value) ? value : 'false'
  end

  # Whether expiries are set and offered to moderators
  def enabled?
    mode != 'false'
  end

  # Whether this user gets the standing page instead of the upstream one
  # @param user [User, nil]
  def visible_to?(user)
    case mode
    when 'true'
      user.present?
    when 'admins'
      LocalEventsFeature.admin?(user)
    else
      false
    end
  end

  # @return [Integer] 0 means new strikes get no expiry
  def default_expiry_days
    parse_cached(:default_expiry_days, 'FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS', DEFAULT_EXPIRY_DAYS) do |raw|
      days = Integer(raw, 10)
      days if days.between?(0, MAX_EXPIRY_DAYS)
    end
  end

  # @return [Array<Integer>] points needed for warned, limited and at_risk
  def thresholds
    parse_cached(:thresholds, 'FURSTODON_STANDING_THRESHOLDS', DEFAULT_THRESHOLDS) do |raw|
      values = raw.split(',').map { |part| Integer(part.strip, 10) }
      values if values.size == 3 && values.first.positive? && values.each_cons(2).all? { |a, b| a < b }
    end
  end

  # @return [Hash{String => Integer}] points per AccountWarning action
  def weights
    parse_cached(:weights, 'FURSTODON_STANDING_WEIGHTS', DEFAULT_WEIGHTS) do |raw|
      pairs = raw.split(',').map { |pair| pair.split(':', 2).map(&:strip) }
      next unless pairs.all? { |action, points| DEFAULT_WEIGHTS.key?(action) && points.to_s.match?(/\A\d+\z/) }

      DEFAULT_WEIGHTS.merge(pairs.to_h { |action, points| [action, points.to_i] }).freeze
    end
  end

  # Turns a moderator's choice into an expiry time.
  # @param choice [String, Integer, nil] a number of days, 'never', or blank
  #   for the default
  # @param from [Time]
  # @return [Time, nil]
  def expires_at_for(choice, from: Time.now.utc)
    return unless enabled?

    days = choice.presence || default_expiry_days
    return if days.to_s == NEVER

    days = Integer(days.to_s, 10)
    raise ArgumentError, "expiry out of range: #{days}" unless days.between?(0, MAX_EXPIRY_DAYS)

    from + days.days unless days.zero?
  end

  # Whether a moderator's choice is one expires_at_for accepts
  def valid_expiry_choice?(choice)
    return true if choice.blank? || choice.to_s == NEVER

    Integer(choice.to_s, 10).between?(1, MAX_EXPIRY_DAYS)
  rescue ArgumentError
    false
  end

  # Parses an environment variable once per distinct value, warning about
  # an invalid one instead of failing the request.
  def parse_cached(key, name, default)
    raw = ENV.fetch(name, '').to_s.strip
    return default if raw.empty?

    @parsed ||= {}
    cached = @parsed[key]
    return cached[1] if cached && cached[0] == raw

    value = begin
      yield(raw)
    rescue ArgumentError
      nil
    end

    if value.nil?
      Rails.logger.warn("#{name}=#{raw.inspect} is invalid, using the default")
      value = default
    end

    @parsed[key] = [raw, value]
    value
  end
  private_class_method :parse_cached
end
