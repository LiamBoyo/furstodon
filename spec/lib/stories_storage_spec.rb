# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StoriesStorage do
  let(:r2_env) do
    {
      S3_ENABLED: 'true',
      S3_BUCKET: 'furstodon-media',
      S3_ENDPOINT: 'https://example-account.eu.r2.cloudflarestorage.com',
      S3_REGION: 'auto',
      S3_ALIAS_HOST: 'media.example.com',
      AWS_ACCESS_KEY_ID: 'media-key',
      AWS_SECRET_ACCESS_KEY: 'media-secret',
      FURSTODON_STORIES_S3_BUCKET: 'furstodon-stories',
      FURSTODON_STORIES_AWS_ACCESS_KEY_ID: 'stories-key',
      FURSTODON_STORIES_AWS_SECRET_ACCESS_KEY: 'stories-secret',
    }
  end

  describe '.configured?' do
    it 'is true on the local filesystem' do
      ClimateControl.modify(S3_ENABLED: nil) { expect(described_class.configured?).to be true }
    end

    it 'is true with a private bucket of its own' do
      ClimateControl.modify(**r2_env) { expect(described_class.configured?).to be true }
    end

    it 'fails closed without a private bucket or with the media bucket' do
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_S3_BUCKET: nil) { expect(described_class.configured?).to be false }
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_S3_BUCKET: ' ') { expect(described_class.configured?).to be false }
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_S3_BUCKET: 'furstodon-media') { expect(described_class.configured?).to be false }
    end

    it 'fails closed on Swift and Azure' do
      ClimateControl.modify(S3_ENABLED: nil, SWIFT_ENABLED: 'true') { expect(described_class.configured?).to be false }
      ClimateControl.modify(S3_ENABLED: nil, AZURE_ENABLED: 'true') { expect(described_class.configured?).to be false }
    end
  end

  describe 'the stories switch' do
    it 'stays off when the storage is not configured' do
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_S3_BUCKET: nil, FURSTODON_STORIES_ENABLED: 'true') do
        expect(StoriesFeature.enabled?).to be false
        expect(StoriesFeature.usable_by?(Fabricate(:user))).to be false
      end
    end

    it 'turns on once the private bucket is set' do
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_ENABLED: 'true') do
        expect(StoriesFeature.enabled?).to be true
      end
    end
  end

  describe '.url_ttl' do
    it 'defaults to 60 seconds and keeps values in range' do
      ClimateControl.modify(FURSTODON_STORIES_URL_TTL: nil) { expect(described_class.url_ttl).to eq 60 }
      ClimateControl.modify(FURSTODON_STORIES_URL_TTL: '120') { expect(described_class.url_ttl).to eq 120 }
      ClimateControl.modify(FURSTODON_STORIES_URL_TTL: '10') { expect(described_class.url_ttl).to eq 10 }
      ClimateControl.modify(FURSTODON_STORIES_URL_TTL: '300') { expect(described_class.url_ttl).to eq 300 }
    end

    it 'falls back to 60 seconds for invalid or out-of-range values' do
      %w(9 301 0 -5 abc 1.5).each do |value|
        ClimateControl.modify(FURSTODON_STORIES_URL_TTL: value) { expect(described_class.url_ttl).to eq 60 }
      end
    end
  end

  describe '.delivery' do
    it 'always proxies on the filesystem' do
      ClimateControl.modify(S3_ENABLED: nil, FURSTODON_STORIES_MEDIA_DELIVERY: 'redirect') { expect(described_class.delivery).to eq 'proxy' }
    end

    it 'redirects by default on S3 and accepts proxy' do
      ClimateControl.modify(**r2_env) { expect(described_class.delivery).to eq 'redirect' }
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_MEDIA_DELIVERY: 'Proxy') { expect(described_class.delivery).to eq 'proxy' }
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_MEDIA_DELIVERY: 'bogus') { expect(described_class.delivery).to eq 'redirect' }
    end
  end

  describe '.csp_host' do
    it 'is the S3 endpoint origin when signed URLs are used' do
      ClimateControl.modify(**r2_env) do
        expect(described_class.csp_host).to eq 'https://example-account.eu.r2.cloudflarestorage.com'
      end
    end

    it 'is nil when stories cannot use S3 or media is proxied' do
      ClimateControl.modify(S3_ENABLED: nil) { expect(described_class.csp_host).to be_nil }
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_S3_BUCKET: nil) { expect(described_class.csp_host).to be_nil }
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_MEDIA_DELIVERY: 'proxy') { expect(described_class.csp_host).to be_nil }
    end
  end

  describe '.paperclip_options' do
    it 'uses the private bucket, its own keys and no alias or ACL on S3' do
      ClimateControl.modify(**r2_env) do
        options = described_class.paperclip_options

        expect(options[:storage]).to eq :s3
        expect(options[:path]).to eq 'stories/:story_storage_token.jpg'
        expect(options[:url]).to eq ':s3_path_url'
        expect(options[:s3_host_alias]).to be_nil
        expect(options[:s3_permissions].call).to be_nil
        expect(options[:s3_headers]).to eq('Cache-Control' => 'private, max-age=60')
        expect(options[:s3_credentials]).to eq(bucket: 'furstodon-stories', access_key_id: 'stories-key', secret_access_key: 'stories-secret')
        expect(options[:s3_options]).to include(endpoint: 'https://example-account.eu.r2.cloudflarestorage.com', force_path_style: true, signature_version: 'v4')
      end
    end

    it 'falls back to the media endpoint, region and keys' do
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_AWS_ACCESS_KEY_ID: nil, FURSTODON_STORIES_AWS_SECRET_ACCESS_KEY: nil) do
        options = described_class.paperclip_options

        expect(options[:s3_region]).to eq 'auto'
        expect(options[:s3_credentials]).to include(access_key_id: 'media-key', secret_access_key: 'media-secret')
        expect(described_class.own_credentials?).to be false
      end
    end

    it 'prefers its own endpoint and region' do
      ClimateControl.modify(**r2_env, FURSTODON_STORIES_S3_ENDPOINT: 'https://other.example', FURSTODON_STORIES_S3_REGION: 'eu-west-1') do
        expect(described_class.paperclip_options[:s3_region]).to eq 'eu-west-1'
        expect(described_class.paperclip_options[:s3_options][:endpoint]).to eq 'https://other.example'
      end
    end

    it 'keeps files outside public/ on the filesystem' do
      ClimateControl.modify(S3_ENABLED: nil, FURSTODON_STORIES_ROOT_PATH: nil) do
        options = described_class.paperclip_options

        expect(options[:storage]).to eq :filesystem
        expect(options[:path]).to start_with Rails.root.join('tmp', 'stories').to_s
        expect(options[:path]).to_not include Rails.public_path.to_s
      end
    end
  end

  describe '.object_key' do
    it 'puts live and held objects under their own prefixes' do
      expect(described_class.object_key('abc')).to eq 'stories/abc.jpg'
      expect(described_class.object_key('abc', prefix: described_class::HOLD_PREFIX)).to eq 'hold/abc.jpg'
    end
  end
end
