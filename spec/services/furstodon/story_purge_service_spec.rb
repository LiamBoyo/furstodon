# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::StoryPurgeService do
  subject { described_class.new }

  let(:author) { Fabricate(:account) }
  let(:viewer) { Fabricate(:account).tap { |account| account.follow!(author) } }

  def expired_story(**attributes)
    Fabricate(:story, account: author, **attributes).tap { |story| story.update_columns(expires_at: 1.minute.ago) }
  end

  def report!(story)
    report = Fabricate(:report, target_account: author)
    StoryReport.create!(report: report, story: story)
    report
  end

  it 'deletes an expired story with its views and tags' do
    story = Fabricate(:story, account: author)
    StoryView.record!(story, viewer)
    StoryTag.create!(story: story, account: viewer)
    story.update_columns(expires_at: 1.minute.ago)

    expect(subject.call(story)).to be true
    expect(Story.exists?(story.id)).to be false
    expect(StoryView.where(story_id: story.id)).to be_empty
    expect(StoryTag.where(story_id: story.id)).to be_empty
  end

  it 'leaves stories under retention or legal hold alone' do
    retained = expired_story(retained_until: 1.day.from_now)
    held = expired_story(legal_hold_until: 30.days.from_now)

    expect(subject.call(retained)).to be false
    expect(subject.call(held)).to be false
    expect(Story.where(id: [retained.id, held.id]).count).to eq 2
  end

  it 'keeps the reports of a purged story and notes the removal once' do
    story = expired_story(retained_until: 1.minute.ago)
    report = report!(story)

    expect(subject.call(story)).to be true
    expect(Report.exists?(report.id)).to be true
    expect(StoryReport.where(story_id: story.id)).to be_empty
    expect(report.notes.count).to eq 1
    expect(report.notes.first.content).to start_with "[story ##{story.id}]"
    expect(report.notes.first.content).to_not include(story.caption)
  end

  it 'stops before touching the database when the media cannot be deleted, then retries' do
    story = expired_story(retained_until: 1.minute.ago)
    report = report!(story)
    allow(StoriesStorage).to receive(:delete_media!).and_raise(Seahorse::Client::NetworkingError.new(StandardError.new('down')))

    expect { subject.call(story) }.to raise_error(Seahorse::Client::NetworkingError)
    expect(Story.exists?(story.id)).to be true
    expect(report.notes.count).to eq 0

    allow(StoriesStorage).to receive(:delete_media!).and_call_original
    expect(described_class.new.call(story)).to be true
    expect(Story.exists?(story.id)).to be false
  end

  it 'adds no second note when a purge is retried after the note' do
    story = expired_story(retained_until: 1.minute.ago)
    report = report!(story)
    allow(Story).to receive(:transaction).and_raise(ActiveRecord::StatementTimeout)

    expect { subject.call(story) }.to raise_error(ActiveRecord::StatementTimeout)

    allow(Story).to receive(:transaction).and_call_original
    described_class.new.call(story)
    expect(report.notes.count).to eq 1
  end

  describe 'media', :attachment_processing do
    after { FileUtils.rm_rf(StoriesStorage.filesystem_root) }

    it 'removes the live and the held copy of the image' do
      story = Fabricate(:image_story, account: author)
      StoriesStorage.hold_media!(story.image_storage_token)
      held = File.join(StoriesStorage.filesystem_root, StoriesStorage.object_key(story.image_storage_token, prefix: 'hold'))
      live = story.image.path
      story.update_columns(expires_at: 1.minute.ago)

      expect(File.exist?(held)).to be true
      subject.call(story)
      expect(File.exist?(live)).to be false
      expect(File.exist?(held)).to be false
    end
  end

  describe 'on S3' do
    # Named by string so the spec does not load aws-sdk-s3: loading it replaces
    # the Seahorse::Client::NetworkingError stub from config/initializers/paperclip.rb
    # for every later example in the process
    let(:client) { instance_double('Aws::S3::Client', delete_object: nil) } # rubocop:disable RSpec/VerifiedDoubleReference -- see above

    it 'deletes both objects from the stories bucket' do
      story = expired_story(image_storage_token: 'tok')
      allow(StoriesStorage).to receive_messages(s3?: true, bucket: 'furstodon-stories', client: client)

      subject.call(story)

      expect(client).to have_received(:delete_object).with(bucket: 'furstodon-stories', key: 'stories/tok.jpg')
      expect(client).to have_received(:delete_object).with(bucket: 'furstodon-stories', key: 'hold/tok.jpg')
    end
  end
end
