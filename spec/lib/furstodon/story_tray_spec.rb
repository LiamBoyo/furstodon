# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::StoryTray do
  let(:viewer) { Fabricate(:account) }

  def followed(**attributes)
    Fabricate(:account, **attributes).tap { |account| viewer.follow!(account) }
  end

  def verified(**attributes)
    Fabricate(:account, badge_level: 'user', **attributes)
  end

  def post_story(account, visibility = 'followers')
    Fabricate(:story, account: account, visibility: visibility)
  end

  def tray(show_discovery: true)
    described_class.new(viewer, show_discovery: show_discovery)
  end

  describe 'the order rule' do
    it 'always puts followed authors before discover, even when discover is newer' do
      friend = followed
      post_story(friend)
      stranger = verified
      post_story(stranger, 'public')

      result = tray

      expect(result.following.map(&:account)).to eq [friend]
      expect(result.discover.map(&:account)).to eq [stranger]
      expect(result.discover.first.latest_id).to be > result.following.first.latest_id
    end

    it 'puts authors with unseen stories before fully seen ones' do
      seen_author = followed
      seen_story = post_story(seen_author)
      unseen_author = followed
      post_story(unseen_author)
      StoryView.record!(seen_story, viewer)
      newer_seen = post_story(seen_author)
      StoryView.record!(newer_seen, viewer)

      expect(tray.following.map(&:account)).to eq [unseen_author, seen_author]
      expect(tray.following.map(&:seen?)).to eq [false, true]
    end

    it 'orders each part by the latest story, newest first' do
      older = followed
      newer = followed
      post_story(older)
      post_story(newer)

      expect(tray.following.map(&:account)).to eq [newer, older]
    end

    it 'treats an author with one unseen story as unseen' do
      author = followed
      first = post_story(author)
      post_story(author)
      StoryView.record!(first, viewer)

      group = tray.following.find { |entry| entry.account == author }
      expect(group.unseen_count).to eq 1
      expect(group.seen?).to be false
    end

    it 'runs stories oldest first within an author' do
      author = followed
      first = post_story(author)
      second = post_story(author)

      expect(tray.following.first.stories).to eq [first, second]
    end

    it 'never puts a story in both sections' do
      author = followed(badge_level: 'user')
      post_story(author, 'public')

      expect(tray.following.map(&:account)).to eq [author]
      expect(tray.discover).to be_empty
    end

    it 'caps the following section, dropping the least recent authors' do
      stub_const('Furstodon::StoryTray::MAX_FOLLOWING_AUTHORS', 2)
      authors = Array.new(3) { followed.tap { |author| post_story(author) } }

      expect(tray.following.map(&:account)).to eq authors.last(2).reverse
    end
  end

  describe 'following' do
    it 'shows only visible stories of followed authors' do
      friend = followed
      visible = post_story(friend)
      post_story(friend, 'close_friends')
      post_story(verified, 'public')

      expect(tray.following.flat_map(&:stories)).to eq [visible]
    end

    it 'marks authors that tagged the viewer' do
      friend = followed
      story = post_story(friend)
      StoryTag.create!(story: story, account: viewer)

      expect(tray.following.first.tagged).to be true
    end
  end

  describe 'discover' do
    it 'is empty when the viewer turned it off' do
      post_story(verified, 'public')

      expect(tray(show_discovery: false).discover).to be_empty
    end

    it 'holds at most 20 stories, newest first' do
      stub_const('Furstodon::StoryTray::DISCOVER_LIMIT', 2)
      author = verified
      post_story(author, 'public')
      second = post_story(author, 'public')
      third = post_story(author, 'public')

      expect(tray.discover.flat_map(&:stories)).to eq [second, third]
    end

    it 'leaves out unverified, locked, silenced, suspended and undiscoverable authors' do
      [verified(locked: true), verified(silenced_at: Time.now.utc), verified(discoverable: false)].each { |author| post_story(author, 'public') }
      # Lost the badge after posting
      post_story(verified, 'public').account.update!(badge_level: 'unverified')
      suspended = verified
      post_story(suspended, 'public')
      suspended.suspend!

      expect(tray.discover).to be_empty
    end

    it 'keeps authors whose discoverable flag was never set' do
      author = verified(discoverable: nil)
      post_story(author, 'public')

      expect(tray.discover.map(&:account)).to eq [author]
    end

    it 'leaves out non-public, frozen, expired and own stories' do
      author = verified
      post_story(author, 'followers')
      Fabricate(:story, account: author, visibility: 'public', frozen_at: Time.now.utc)
      post_story(author, 'public').update!(expires_at: 1.second.ago)
      post_story(viewer.tap { |account| account.update!(badge_level: 'user') }, 'public')

      expect(tray.discover).to be_empty
    end

    it 'leaves out authors that hid, blocked or were blocked or muted by the viewer' do
      hiding = verified
      StoryAudienceEntry.create!(account: hiding, target_account: viewer, list_type: :hidden)
      blocking = verified.tap { |author| author.block!(viewer) }
      blocked = verified.tap { |author| viewer.block!(author) }
      muted = verified.tap { |author| viewer.mute!(author) }
      [hiding, blocking, blocked, muted].each { |author| post_story(author, 'public') }

      expect(tray.discover).to be_empty
    end
  end
end
