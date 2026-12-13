# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Story::Visibility do
  let(:author) { Fabricate(:account, badge_level: 'user') }
  let(:viewer) { Fabricate(:account) }

  def story(visibility = 'followers', **attributes)
    Fabricate(:story, account: author, visibility: visibility, **attributes)
  end

  def follow!
    viewer.follow!(author)
  end

  def close_friend!
    follow!
    StoryAudienceEntry.create!(account: author, target_account: viewer, list_type: :close_friends)
  end

  def visible?(record, as: viewer)
    Story.visible_to(as).exists?(record.id)
  end

  it 'matches the enum values it hardcodes' do
    expect(Story.visibilities).to eq('followers' => described_class::VISIBILITY_FOLLOWERS, 'close_friends' => described_class::VISIBILITY_CLOSE_FRIENDS, 'public' => described_class::VISIBILITY_PUBLIC)
    expect(StoryAudienceEntry.list_types).to eq('close_friends' => described_class::LIST_CLOSE_FRIENDS, 'hidden' => described_class::LIST_HIDDEN)
    expect(Account.badge_levels['unverified']).to eq 0
  end

  describe 'by visibility' do
    # [visibility, follows?, close friend?, author verified?, visible?]
    [
      ['followers',     false, false, true,  false],
      ['followers',     true,  false, true,  true],
      ['close_friends', false, false, true,  false],
      ['close_friends', true,  false, true,  false],
      ['close_friends', true,  true,  true,  true],
      ['public',        false, false, true,  true],
      ['public',        true,  false, true,  true],
      ['public',        false, false, false, false],
      ['public',        true,  false, false, true],
    ].each do |visibility, follows, close, verified, expected|
      it "#{expected ? 'shows' : 'hides'} a #{visibility} story (follows: #{follows}, close friend: #{close}, verified author: #{verified})" do
        record = story(visibility)
        close ? close_friend! : (follow! if follows)
        author.update!(badge_level: 'unverified') unless verified

        expect(visible?(record)).to be expected
      end
    end
  end

  it 'stops showing close friends stories after an unfollow, while the entry stays' do
    record = story('close_friends')
    close_friend!
    viewer.unfollow!(author)

    expect(visible?(record)).to be false
    expect(StoryAudienceEntry.exists?(account: author, target_account: viewer)).to be true
  end

  describe 'the hidden list' do
    %w(followers close_friends public).each do |visibility|
      it "hides a #{visibility} story from a listed account" do
        record = story(visibility)
        close_friend! if visibility == 'close_friends'
        follow! unless viewer.following?(author)
        StoryAudienceEntry.create!(account: author, target_account: viewer, list_type: :hidden)

        expect(visible?(record)).to be false
      end
    end

    it 'hides the story only from the listed account' do
      record = story('public')
      StoryAudienceEntry.create!(account: author, target_account: viewer, list_type: :hidden)

      expect(visible?(record, as: Fabricate(:account))).to be true
    end
  end

  describe 'blocks and mutes' do
    let!(:record) { story('public') }

    before { follow! }

    it 'hides the story when the author blocks the viewer' do
      author.block!(viewer)

      expect(visible?(record)).to be false
    end

    it 'hides the story when the viewer blocks the author' do
      viewer.block!(author)

      expect(visible?(record)).to be false
    end

    it 'hides the story when the viewer mutes the author' do
      viewer.mute!(author)

      expect(visible?(record)).to be false
    end

    it 'shows the story again once a temporary mute has expired' do
      viewer.mute!(author, duration: 60)
      Mute.find_by(account: viewer, target_account: author).update_column(:expires_at, 1.minute.ago)

      expect(visible?(record)).to be true
    end
  end

  describe 'story and author state' do
    before { follow! }

    it 'hides deleted, frozen and expired stories' do
      expect(visible?(story(deleted_at: Time.now.utc))).to be false
      expect(visible?(story(frozen_at: Time.now.utc))).to be false
      expect(visible?(story.tap { |record| record.update!(expires_at: 1.second.ago) })).to be false
    end

    it 'hides stories of suspended authors' do
      record = story
      author.suspend!

      expect(visible?(record)).to be false
    end

    it 'never shows stories of remote accounts' do
      remote = Fabricate(:account, domain: 'remote.example', badge_level: 'user')
      record = Fabricate.build(:story, account: remote, visibility: 'public', expires_at: 1.hour.from_now)
      record.save!(validate: false)

      expect(visible?(record)).to be false
    end
  end

  describe 'the author' do
    it 'is not part of visible_to' do
      expect(visible?(story, as: author)).to be false
    end

    it 'can access their own frozen story but not a deleted or expired one' do
      frozen = story(frozen_at: Time.now.utc)
      deleted = story(deleted_at: Time.now.utc)
      expired = story.tap { |record| record.update!(expires_at: 1.second.ago) }

      expect(Story.accessible_by(author)).to contain_exactly(frozen)
      expect(Story.accessible_by(author)).to_not include(deleted, expired)
    end
  end

  it 'gives nothing to a signed-out viewer' do
    expect(Story.visible_to(nil)).to be_empty
    expect(Story.accessible_by(nil)).to be_empty
  end

  it 'lets accessible_by combine own and visible stories' do
    follow!
    theirs = story
    mine = Fabricate(:story, account: viewer)
    Fabricate(:story, account: Fabricate(:account))

    expect(Story.accessible_by(viewer)).to contain_exactly(theirs, mine)
    expect(theirs.visible_to?(viewer)).to be true
  end
end
