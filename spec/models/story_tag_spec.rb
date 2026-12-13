# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StoryTag do
  let(:author) { Fabricate(:account) }
  let(:story) { Fabricate(:story, account: author) }

  def follower
    Fabricate(:account).tap { |account| account.follow!(author) }
  end

  it 'tags an account that can see the story' do
    expect(described_class.new(story: story, account: follower)).to be_valid
  end

  it 'refuses an account that cannot see the story' do
    expect(described_class.new(story: story, account: Fabricate(:account))).to_not be_valid
  end

  it 'refuses close friends stories for followers off the list' do
    close_story = Fabricate(:story, account: author, visibility: 'close_friends')

    expect(described_class.new(story: close_story, account: follower)).to_not be_valid
  end

  it 'refuses hidden, blocked, blocking, muting and muted accounts' do
    hidden = follower
    StoryAudienceEntry.create!(account: author, target_account: hidden, list_type: :hidden)
    blocked = follower.tap { |account| author.block!(account) }
    blocking = follower.tap { |account| account.block!(author) }
    muting = follower.tap { |account| account.mute!(author) }
    muted = follower.tap { |account| author.mute!(account) }

    [hidden, blocked, blocking, muting, muted].each do |account|
      expect(described_class.new(story: story, account: account)).to_not be_valid
    end
  end

  it 'refuses the author' do
    expect(described_class.new(story: story, account: author)).to_not be_valid
  end

  it 'allows at most five tags per story' do
    5.times { described_class.create!(story: story, account: follower) }

    tag = described_class.new(story: story, account: follower)
    expect(tag).to_not be_valid
    expect(tag.errors[:base]).to be_present
  end

  it 'tags an account once' do
    account = follower
    described_class.create!(story: story, account: account)

    expect(described_class.new(story: story, account: account)).to_not be_valid
  end
end
