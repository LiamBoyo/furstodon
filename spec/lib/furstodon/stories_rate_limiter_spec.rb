# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::StoriesRateLimiter do
  let(:account) { Fabricate(:account) }

  def limiter(family = :stories)
    described_class.new(account, family: family)
  end

  around do |example|
    ClimateControl.modify(FURSTODON_STORIES_DAILY_LIMIT: '3', FURSTODON_STORIES_REPORT_LIMIT: nil) { example.run }
  end

  it 'reads its limits from the environment, with defaults' do
    expect(described_class.families[:stories][:limit]).to eq 3
    expect(described_class.families[:story_reports][:limit]).to eq 20

    ClimateControl.modify(FURSTODON_STORIES_DAILY_LIMIT: 'zero') { expect(described_class.families[:stories][:limit]).to eq 10 }
    ClimateControl.modify(FURSTODON_STORIES_DAILY_LIMIT: '-1') { expect(described_class.families[:stories][:limit]).to eq 10 }
  end

  it 'allows up to the limit, then refuses without counting further' do
    3.times { limiter.record! }

    expect { limiter.record! }.to raise_error(Mastodon::RateLimitExceededError)
    expect(limiter.remaining).to eq 0
    expect(limiter.to_headers['X-RateLimit-Remaining']).to eq '0'
  end

  it 'gives the slot back on rollback' do
    3.times { limiter.record! }
    limiter.rollback!

    expect(limiter.remaining).to eq 1
    expect { limiter.record! }.to_not raise_error
  end

  it 'lets only one of two parallel requests at limit - 1 through' do
    2.times { limiter.record! }

    results = Array.new(2) do
      Thread.new do
        limiter.record!
        :ok
      rescue Mastodon::RateLimitExceededError
        :limited
      end
    end.map(&:value)

    expect(results).to contain_exactly(:ok, :limited)
    expect(limiter.remaining).to eq 0
  end

  it 'counts per account and per family' do
    3.times { limiter.record! }

    expect { described_class.new(Fabricate(:account), family: :stories).record! }.to_not raise_error
    expect { limiter(:story_reports).record! }.to_not raise_error
  end

  it 'starts a fresh window after midnight UTC' do
    travel_to Time.utc(2026, 12, 11, 23, 0, 0) do
      3.times { limiter.record! }
      expect { limiter.record! }.to raise_error(Mastodon::RateLimitExceededError)
    end

    travel_to Time.utc(2026, 12, 12, 0, 1, 0) do
      expect { limiter.record! }.to_not raise_error
    end
  end

  it 'reports when the window resets' do
    travel_to Time.utc(2026, 12, 11, 15, 0, 0) do
      expect(limiter.to_headers['X-RateLimit-Reset']).to start_with '2026-12-12T00:00:00'
      expect(limiter.to_headers['X-RateLimit-Limit']).to eq '3'
    end
  end
end
