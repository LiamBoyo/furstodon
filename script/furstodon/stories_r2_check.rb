# frozen_string_literal: true

# Furstodon: checks the private bucket of the stories, step by step, with the
# settings the app itself uses (see StoriesStorage). Run it inside the web
# container, before stories are turned on:
#
#   bin/rails runner script/furstodon/stories_r2_check.rb [--expiry]
#
# --expiry also waits until a signed address runs out (a minute by default).
# Writes a few tiny objects and deletes them again. Never prints any key.
# Exits with 1 when something failed.

require 'net/http'

# rubocop:disable I18n/RailsI18n/DecorateString -- for the server's admin only

class StoriesBucketCheck
  BODY = "\xFF\xD8\xFF\xE0furstodon stories check\xFF\xD9".b.freeze

  def initialize(expiry: false)
    @expiry = expiry
    @failed = false
    @token = "_check/#{SecureRandom.hex(12)}"
  end

  # @return [Boolean] whether everything passed
  def run
    return false unless configured?

    step('2. Upload') { client.put_object(bucket: bucket, key: live_key, body: BODY, content_type: 'image/jpeg') && true }
    step('3. Size and type') { uploaded_as_expected? }
    signed = step('4. Signed address') { response(signed_url) == ['200', BODY] }
    puts '   Set FURSTODON_STORIES_MEDIA_DELIVERY=proxy if this cannot be fixed.' unless signed
    step('5. Closed without a signature') { %w(400 401 403).include?(response(signed_url.split('?').first).first) }
    check_public_host
    check_expiry
    step('8. Legal hold copy, then delete') { hold_and_delete }
    check_lifecycle
    check_media_bucket

    !@failed
  ensure
    clean_up
  end

  private

  def configured?
    puts "Bucket: #{bucket || '(none)'}, endpoint: #{StoriesStorage.endpoint || '(AWS)'}, region: #{StoriesStorage.region}"
    step('1. Configuration') { StoriesStorage.s3? && StoriesStorage.configured? }
  end

  def check_public_host
    host = ENV['S3_ALIAS_HOST'].presence || ENV['S3_CLOUDFRONT_HOST'].presence
    return skip('6. Not on the public media host', 'S3_ALIAS_HOST is not set') if host.nil?

    step('6. Not on the public media host') { response("https://#{host}/#{live_key}").first != '200' }
  end

  def check_expiry
    return skip('7. Signed address runs out', 'run with --expiry') unless @expiry

    step('7. Signed address runs out') do
      url = signed_url
      sleep StoriesStorage.url_ttl + 5
      response(url).first == '403'
    end
  end

  # Rules may only delete what is under stories/, never what is under hold/
  def check_lifecycle
    rules = client.get_bucket_lifecycle_configuration(bucket: bucket).rules
    deleting = rules.select { |rule| rule.status == 'Enabled' && rule.expiration }
    prefixes = deleting.map { |rule| rule.filter&.prefix || rule.filter&.and&.prefix || rule.prefix || '' }

    step('9. Lifecycle rule') { prefixes.any? && prefixes.all? { |prefix| prefix.start_with?("#{StoriesStorage::LIVE_PREFIX}/") } }
  rescue Aws::S3::Errors::AccessDenied
    skip('9. Lifecycle rule', 'this key may not read it, look at the Cloudflare dashboard')
  rescue Aws::S3::Errors::NoSuchLifecycleConfiguration
    step('9. Lifecycle rule') { false }
  end

  # The stories key must not reach the public media
  def check_media_bucket
    media_bucket = ENV['S3_BUCKET'].presence
    return skip('10. No access to the media bucket', 'S3_BUCKET is not set') if media_bucket.nil?

    step('10. No access to the media bucket') do
      key = "#{@token}.txt"
      client.put_object(bucket: media_bucket, key: key, body: 'check')
      client.delete_object(bucket: media_bucket, key: key)
      puts '   Give the stories a key of their own that only works on their bucket.'
      false
    rescue Aws::S3::Errors::AccessDenied
      true
    end
  end

  def uploaded_as_expected?
    head = client.head_object(bucket: bucket, key: live_key)
    head.content_length == BODY.bytesize && head.content_type == 'image/jpeg'
  end

  def hold_and_delete
    StoriesStorage.hold_media!(@token)
    held = StoriesStorage.read_media(@token, prefix: StoriesStorage::HOLD_PREFIX)&.b
    StoriesStorage.delete_media!(@token)

    held == BODY && [StoriesStorage::LIVE_PREFIX, StoriesStorage::HOLD_PREFIX].all? { |prefix| StoriesStorage.read_media(@token, prefix: prefix).nil? }
  end

  def step(name)
    passed = yield
    report(passed ? 'PASS' : 'FAIL', name)
    passed
  rescue => e
    # The message of a storage error may hold an address; its class is enough
    report('FAIL', "#{name} (#{e.class})")
    false
  end

  def report(result, name)
    @failed = true if result == 'FAIL'
    puts "#{result} #{name}"
  end

  def skip(name, reason)
    report('SKIP', "#{name}: #{reason}")
  end

  def clean_up
    StoriesStorage.delete_media!(@token) if StoriesStorage.s3? && StoriesStorage.configured?
  rescue => e
    puts "Could not delete the test objects (#{e.class}): #{live_key}"
  end

  def response(url)
    result = Net::HTTP.get_response(URI.parse(url))
    [result.code, result.body&.b]
  end

  # Signed here even in proxy mode, to tell whether redirects would work
  def signed_url
    Aws::S3::Presigner.new(client: client).presigned_url(:get_object, bucket: bucket, key: live_key, expires_in: StoriesStorage.url_ttl)
  end

  def live_key
    StoriesStorage.object_key(@token)
  end

  def bucket
    StoriesStorage.bucket
  end

  def client
    @client ||= StoriesStorage.client
  end
end

# rubocop:enable I18n/RailsI18n/DecorateString

exit(StoriesBucketCheck.new(expiry: ARGV.include?('--expiry')).run ? 0 : 1)
