# frozen_string_literal: true

# Furstodon: opt-in backfill for strikes issued before strike expiry existed.
# Dry run by default; pass APPLY=1 to write.
#
#   bin/rails furstodon:standing:backfill_expiry DAYS=90 BEFORE=2026-12-10
#
# DAYS defaults to FURSTODON_STANDING_DEFAULT_EXPIRY_DAYS (90). BEFORE (an
# ISO 8601 date or time) limits it to strikes created before then.
namespace :furstodon do
  namespace :standing do
    desc 'Give strikes without an expiry one of created_at + DAYS (dry run unless APPLY=1)'
    task backfill_expiry: :environment do
      days = Integer(ENV.fetch('DAYS', StandingFeature.default_expiry_days.to_s), 10)
      before = ENV['BEFORE'].presence && Time.iso8601(ENV['BEFORE'].include?('T') ? ENV['BEFORE'] : "#{ENV['BEFORE']}T00:00:00Z")
      backfill = StandingExpiryBackfill.new(days:, before:)
      apply = ENV['APPLY'] == '1'

      result = apply ? backfill.apply! : backfill.preview

      puts "#{apply ? 'Updated' : 'Would update'} #{result.total} strike(s) to expire #{days} day(s) after they were issued#{" (created before #{before.iso8601})" if before}:"
      puts "  #{result.expired} already past that and now expired, #{result.active} still active"
      puts 'Dry run, nothing written. Run again with APPLY=1 to write.' unless apply
    end
  end
end
