# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StoryAudienceEntry do
  let(:owner) { Fabricate(:account) }
  let(:follower) { Fabricate(:account).tap { |account| account.follow!(owner) } }
  let(:stranger) { Fabricate(:account) }

  describe 'close friends' do
    it 'accepts a follower' do
      expect(described_class.new(account: owner, target_account: follower, list_type: :close_friends)).to be_valid
    end

    it 'refuses someone who does not follow the owner' do
      entry = described_class.new(account: owner, target_account: stranger, list_type: :close_friends)

      expect(entry).to_not be_valid
      expect(entry.errors[:target_account]).to be_present
    end

    it 'keeps an entry after an unfollow, but reports it' do
      entry = described_class.create!(account: owner, target_account: follower, list_type: :close_friends)
      follower.unfollow!(owner)

      expect(entry.reload).to be_present
      expect(entry.following?).to be false
    end
  end

  describe 'hidden' do
    it 'accepts any local account' do
      expect(described_class.new(account: owner, target_account: stranger, list_type: :hidden)).to be_valid
    end

    it 'takes the account off the close friends list' do
      described_class.create!(account: owner, target_account: follower, list_type: :close_friends)
      described_class.create!(account: owner, target_account: follower, list_type: :hidden)

      expect(described_class.where(account: owner, target_account: follower).pluck(:list_type)).to eq ['hidden']
    end
  end

  it 'refuses the owner, remote accounts and duplicates' do
    expect(described_class.new(account: owner, target_account: owner, list_type: :hidden)).to_not be_valid
    expect(described_class.new(account: owner, target_account: Fabricate(:account, domain: 'remote.example'), list_type: :hidden)).to_not be_valid

    described_class.create!(account: owner, target_account: stranger, list_type: :hidden)
    expect(described_class.new(account: owner, target_account: stranger, list_type: :hidden)).to_not be_valid
  end

  it 'rejects unknown list types' do
    expect(described_class.new(account: owner, target_account: stranger, list_type: :everyone)).to_not be_valid
  end

  it 'holds at most 150 accounts per list' do
    stub_const('StoryAudienceEntry::MAX_ENTRIES', 2)
    2.times { described_class.create!(account: owner, target_account: Fabricate(:account), list_type: :hidden) }

    entry = described_class.new(account: owner, target_account: stranger, list_type: :hidden)
    expect(entry).to_not be_valid
    expect(entry.errors[:base]).to be_present
    expect(described_class.new(account: owner, target_account: follower, list_type: :close_friends)).to be_valid
  end
end
