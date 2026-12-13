# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::DeleteStoryService do
  subject { described_class.new }

  let(:author) { Fabricate(:account) }
  let(:story) { Fabricate(:story, account: author) }

  it 'purges an unreported story at once' do
    subject.call(author, story)

    expect(Story.exists?(story.id)).to be false
  end

  it 'hides a reported story but keeps it for moderators until retention ends' do
    story.update!(retained_until: 5.days.from_now)

    subject.call(author, story)

    expect(story.reload.deleted_at).to be_present
    expect(Story.accessible_by(author)).to_not include(story)
  end

  it 'only lets the author delete' do
    expect { subject.call(Fabricate(:account), story) }.to raise_error(Mastodon::NotPermittedError)
    expect(story.reload.deleted_at).to be_nil
  end

  it 'hides the story even when the media cannot be deleted yet' do
    allow(StoriesStorage).to receive(:delete_media!).and_raise(Seahorse::Client::NetworkingError.new(StandardError.new('down')))

    expect(subject.call(author, story)).to be false
    expect(story.reload.deleted_at).to be_present
  end
end
