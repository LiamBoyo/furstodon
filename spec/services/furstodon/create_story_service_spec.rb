# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::CreateStoryService do
  subject { described_class.new }

  let(:account) { Fabricate(:account) }
  let(:text_attributes) { { kind: 'text', caption: 'Hello', background_color_from: '#112233' } }

  def remaining
    Furstodon::StoriesRateLimiter.new(account, family: :stories).remaining
  end

  def follower
    Fabricate(:account).tap { |follower| follower.follow!(account) }
  end

  def stored_files
    Dir.glob(File.join(StoriesStorage.filesystem_root, StoriesStorage::LIVE_PREFIX, '*'))
  end

  it 'posts a story with tags and counts it against the daily limit' do
    tagged = follower

    story = subject.call(account, text_attributes, tag_account_ids: [tagged.id.to_s, tagged.id])

    expect(story).to be_persisted
    expect(story.tags.map(&:account)).to eq [tagged]
    expect(remaining).to eq Furstodon::StoriesRateLimiter::DEFAULT_STORIES_LIMIT - 1
    expect(subject.rate_limiter.to_headers['X-RateLimit-Remaining']).to eq remaining.to_s
  end

  it 'ignores attributes that may not be set' do
    story = subject.call(account, text_attributes.merge(frozen_at: Time.now.utc, expires_at: 1.year.from_now, account_id: Fabricate(:account).id, deleted_at: Time.now.utc))

    expect(story.account).to eq account
    expect(story.frozen_at).to be_nil
    expect(story.deleted_at).to be_nil
    expect(story.expires_at).to be < 25.hours.from_now
  end

  it 'refuses accounts banned from stories without counting' do
    account.update!(stories_banned_at: Time.now.utc)

    expect { subject.call(account, text_attributes) }.to raise_error(Mastodon::NotPermittedError)
    expect(Story.count).to eq 0
    expect(remaining).to eq Furstodon::StoriesRateLimiter::DEFAULT_STORIES_LIMIT
  end

  it 'refuses once the daily limit is reached' do
    ClimateControl.modify(FURSTODON_STORIES_DAILY_LIMIT: '1') do
      subject.call(account, text_attributes)

      expect { described_class.new.call(account, text_attributes) }.to raise_error(Mastodon::RateLimitExceededError)
      expect(Story.count).to eq 1
    end
  end

  it 'gives the slot back when the story is invalid' do
    expect { subject.call(account, text_attributes.merge(background_color_from: 'red')) }.to raise_error(ActiveRecord::RecordInvalid)
    expect(remaining).to eq Furstodon::StoriesRateLimiter::DEFAULT_STORIES_LIMIT
  end

  it 'rejects the whole story when a tag is not allowed, without saying why' do
    stranger = Fabricate(:account)

    expect { subject.call(account, text_attributes, tag_account_ids: [follower.id, stranger.id]) }
      .to raise_error(ActiveRecord::RecordInvalid) { |error| expect(error.record.errors.attribute_names).to eq [:tags] }
    expect(Story.count).to eq 0
    expect(StoryTag.count).to eq 0
    expect(remaining).to eq Furstodon::StoriesRateLimiter::DEFAULT_STORIES_LIMIT
  end

  it 'rejects unknown and remote accounts as tags' do
    remote = Fabricate(:account, domain: 'remote.example')

    expect { subject.call(account, text_attributes, tag_account_ids: ['0']) }.to raise_error(ActiveRecord::RecordInvalid)
    expect { described_class.new.call(account, text_attributes, tag_account_ids: [remote.id]) }.to raise_error(ActiveRecord::RecordInvalid)
    expect(Story.count).to eq 0
  end

  it 'rejects more than five tags before counting' do
    ids = Array.new(6) { follower.id }

    expect { subject.call(account, text_attributes, tag_account_ids: ids) }.to raise_error(ActiveRecord::RecordInvalid)
    expect(remaining).to eq Furstodon::StoriesRateLimiter::DEFAULT_STORIES_LIMIT
  end

  describe 'with an image', :attachment_processing do
    let(:image_attributes) { { kind: 'image', image: attachment_fixture('600x400.jpeg') } }

    # Start empty too: other examples may have written story files before
    before { FileUtils.rm_rf(File.join(StoriesStorage.filesystem_root, StoriesStorage::LIVE_PREFIX)) }
    after { FileUtils.rm_rf(File.join(StoriesStorage.filesystem_root, StoriesStorage::LIVE_PREFIX)) }

    it 'stores the processed image' do
      story = subject.call(account, image_attributes)

      expect(File.exist?(story.image.path)).to be true
    end

    it 'leaves no file behind when a tag is refused' do
      expect { subject.call(account, image_attributes, tag_account_ids: [Fabricate(:account).id]) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(stored_files).to be_empty
    end

    it 'gives the slot back when processing fails' do
      allow(Furstodon::StoryImageProcessor).to receive(:make).and_raise(Paperclip::Error, 'broken')

      expect { subject.call(account, image_attributes) }.to raise_error(Paperclip::Error)
      expect(remaining).to eq Furstodon::StoriesRateLimiter::DEFAULT_STORIES_LIMIT
    end
  end
end
