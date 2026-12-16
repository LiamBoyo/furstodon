# frozen_string_literal: true

# Furstodon: where story media lives and how it is handed out.
#
# Story images never go to the public media bucket. With S3_ENABLED=true they
# are stored in their own private bucket (no public domain, no alias), read
# from these variables; every one but the bucket falls back to the media
# settings:
#
#   FURSTODON_STORIES_S3_BUCKET              required, must differ from S3_BUCKET
#   FURSTODON_STORIES_S3_ENDPOINT            S3_ENDPOINT
#   FURSTODON_STORIES_S3_REGION              S3_REGION
#   FURSTODON_STORIES_AWS_ACCESS_KEY_ID      AWS_ACCESS_KEY_ID
#   FURSTODON_STORIES_AWS_SECRET_ACCESS_KEY  AWS_SECRET_ACCESS_KEY
#
# Without S3 the files go to the local filesystem outside public/, so the web
# server never serves them directly. Swift and Azure are not supported.
#
# If S3 is on but the private bucket is missing (or is the media bucket), or
# another object store is in use, configured? is false and StoriesFeature
# keeps stories off: media must never land in a public bucket by mistake.
#
#   FURSTODON_STORIES_URL_TTL         seconds a signed URL stays valid
#                                     (10-300, default 60)
#   FURSTODON_STORIES_MEDIA_DELIVERY  redirect (default) or proxy, the fallback
#                                     when signed URLs do not work
module StoriesStorage
  DEFAULT_URL_TTL = 60
  URL_TTL_RANGE = (10..300)
  DELIVERY_MODES = %w(redirect proxy).freeze

  # Live objects; the bucket lifecycle rule must cover this prefix only
  LIVE_PREFIX = 'stories'
  # Objects under legal hold; never covered by the lifecycle rule
  HOLD_PREFIX = 'hold'

  module_function

  def s3?
    ENV['S3_ENABLED'] == 'true'
  end

  def bucket
    ENV.fetch('FURSTODON_STORIES_S3_BUCKET', '').strip.presence
  end

  def configured?
    return false if ENV['SWIFT_ENABLED'] == 'true' || ENV['AZURE_ENABLED'] == 'true'
    return true unless s3?

    bucket.present? && bucket != ENV.fetch('S3_BUCKET', '').strip
  end

  def url_ttl
    value = Integer(ENV.fetch('FURSTODON_STORIES_URL_TTL', ''), exception: false)
    URL_TTL_RANGE.cover?(value) ? value : DEFAULT_URL_TTL
  end

  # Always proxy on the filesystem: there is nothing to sign
  def delivery
    return 'proxy' unless s3?

    value = ENV.fetch('FURSTODON_STORIES_MEDIA_DELIVERY', 'redirect').to_s.strip.downcase
    DELIVERY_MODES.include?(value) ? value : 'redirect'
  end

  def endpoint
    ENV.fetch('FURSTODON_STORIES_S3_ENDPOINT', '').strip.presence || ENV.fetch('S3_ENDPOINT', '').strip.presence
  end

  def region
    ENV.fetch('FURSTODON_STORIES_S3_REGION', '').strip.presence || ENV.fetch('S3_REGION', '').strip.presence || 'us-east-1'
  end

  def access_key_id
    ENV.fetch('FURSTODON_STORIES_AWS_ACCESS_KEY_ID', '').strip.presence || ENV.fetch('AWS_ACCESS_KEY_ID', nil)
  end

  def secret_access_key
    ENV.fetch('FURSTODON_STORIES_AWS_SECRET_ACCESS_KEY', '').strip.presence || ENV.fetch('AWS_SECRET_ACCESS_KEY', nil)
  end

  # Whether the stories bucket has keys of its own, not the media ones
  def own_credentials?
    ENV.fetch('FURSTODON_STORIES_AWS_ACCESS_KEY_ID', '').strip.present? &&
      ENV.fetch('FURSTODON_STORIES_AWS_SECRET_ACCESS_KEY', '').strip.present?
  end

  # The origin signed URLs point at, for the CSP img-src; nil when the bucket
  # is not set up or media is proxied. Kept while stories are off, because
  # moderators still review what was reported before
  def csp_host
    return unless s3? && configured? && delivery == 'redirect'

    if endpoint
      uri = URI.parse(endpoint)
      "#{uri.scheme}://#{uri.host}#{":#{uri.port}" unless uri.port == uri.default_port}"
    else
      "https://s3.#{region}.amazonaws.com"
    end
  rescue URI::InvalidURIError
    nil
  end

  def filesystem_root
    ENV.fetch('FURSTODON_STORIES_ROOT_PATH') do
      # Parallel test workers (flatware) each get their own folder
      Rails.env.test? ? Rails.root.join('tmp', "stories#{ENV.fetch('TEST_ENV_NUMBER', '')}").to_s : Rails.root.join('storage', 'stories').to_s
    end
  end

  def object_key(token, prefix: LIVE_PREFIX)
    "#{prefix}/#{token}.jpg"
  end

  def s3_options
    options = {
      region: region,
      access_key_id: access_key_id,
      secret_access_key: secret_access_key,
      force_path_style: true,
      http_open_timeout: ENV.fetch('S3_OPEN_TIMEOUT') { '5' }.to_i,
      http_read_timeout: ENV.fetch('S3_READ_TIMEOUT') { '5' }.to_i,
      http_idle_timeout: 5,
      retry_limit: ENV.fetch('S3_RETRY_LIMIT') { '0' }.to_i,
    }
    options[:endpoint] = endpoint if endpoint
    options
  end

  # A client for the stories bucket, for copies, deletes and the check script
  def client
    require 'aws-sdk-s3'
    Aws::S3::Client.new(**s3_options)
  end

  # Deletes the live and the held copy of a story image. Raises when the
  # store fails (Paperclip's own S3 delete swallows errors), so callers can
  # retry; deleting a missing object is not an error.
  def delete_media!(token)
    return if token.blank?

    keys = [object_key(token), object_key(token, prefix: HOLD_PREFIX)]

    if s3?
      keys.each { |key| client.delete_object(bucket: bucket, key: key) }
    else
      keys.each { |key| FileUtils.rm_f(File.join(filesystem_root, key)) }
    end
  end

  # Copies a story image under the hold prefix, which the bucket lifecycle
  # rule does not cover (legal hold)
  def hold_media!(token)
    return if token.blank?

    if s3?
      client.copy_object(bucket: bucket, copy_source: "#{bucket}/#{object_key(token)}", key: object_key(token, prefix: HOLD_PREFIX))
    else
      source = File.join(filesystem_root, object_key(token))
      target = File.join(filesystem_root, object_key(token, prefix: HOLD_PREFIX))
      FileUtils.mkdir_p(File.dirname(target))
      FileUtils.cp(source, target)
    end
  end

  # A short-lived signed GET URL, or nil when media is proxied. Signed here,
  # without a network call.
  def signed_url(token, prefix: LIVE_PREFIX)
    return if token.blank? || delivery == 'proxy'

    # First, because it loads the SDK
    store = client
    Aws::S3::Presigner.new(client: store).presigned_url(:get_object, bucket: bucket, key: object_key(token, prefix: prefix), expires_in: url_ttl)
  end

  # The bytes of a story image, for the proxy; nil when it is gone
  def read_media(token, prefix: LIVE_PREFIX)
    return if token.blank?

    if s3?
      store = client
      begin
        store.get_object(bucket: bucket, key: object_key(token, prefix: prefix)).body.read
      rescue Aws::S3::Errors::NoSuchKey
        nil
      end
    else
      path = File.join(filesystem_root, object_key(token, prefix: prefix))
      File.binread(path) if File.file?(path)
    end
  end

  # Options for has_attached_file; they override the media defaults
  def paperclip_options
    s3? ? s3_paperclip_options : filesystem_paperclip_options
  end

  def s3_paperclip_options
    {
      storage: :s3,
      path: "#{LIVE_PREFIX}/:story_storage_token.jpg",
      url: ':s3_path_url',
      s3_host_alias: nil,
      s3_protocol: 'https',
      s3_region: region,
      s3_permissions: ->(*) {},
      s3_headers: { 'Cache-Control' => 'private, max-age=60' },
      s3_credentials: {
        bucket: bucket,
        access_key_id: access_key_id,
        secret_access_key: secret_access_key,
      },
      s3_options: s3_options.except(:region, :access_key_id, :secret_access_key).merge(signature_version: 'v4'),
    }
  end

  def filesystem_paperclip_options
    {
      storage: :filesystem,
      path: File.join(filesystem_root, LIVE_PREFIX, ':story_storage_token.jpg'),
      # Never served from here: media goes through the API
      url: '/404',
    }
  end
end
