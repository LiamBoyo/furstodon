# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::StoriesCleanupWorker do
  subject { described_class.new }

  let(:author) { Fabricate(:account) }
  let(:viewer) { Fabricate(:account).tap { |account| account.follow!(author) } }

  def story(**attributes)
    Fabricate(:story, account: author, **attributes)
  end

  def expire!(record)
    record.tap { |r| r.update_columns(expires_at: 1.minute.ago) }
  end

  it 'purges expired and deleted stories even with stories switched off' do
    ClimateControl.modify(FURSTODON_STORIES_ENABLED: 'false') do
      expired = expire!(story)
      deleted = story(deleted_at: Time.now.utc)
      live = story

      subject.perform

      expect(Story.where(id: [expired.id, deleted.id])).to be_empty
      expect(Story.exists?(live.id)).to be true
    end
  end

  it 'keeps retained and held stories but drops their views at once' do
    retained = story(retained_until: 3.days.from_now)
    held = story(legal_hold_until: 30.days.from_now)
    [retained, held].each do |record|
      StoryView.record!(record, viewer)
      expire!(record)
    end

    subject.perform

    expect(Story.where(id: [retained.id, held.id]).count).to eq 2
    expect(StoryView.where(story_id: [retained.id, held.id])).to be_empty
  end

  it 'keeps the views of live stories' do
    live = story
    StoryView.record!(live, viewer)

    subject.perform

    expect(StoryView.where(story_id: live.id).count).to eq 1
  end

  it 'purges once the retention is over' do
    record = expire!(story(retained_until: 1.minute.ago))

    subject.perform

    expect(Story.exists?(record.id)).to be false
  end

  it 'cleans up rows of accounts that no longer exist' do
    gone = Fabricate(:account).tap { |account| account.follow!(author) }
    record = story
    StoryView.record!(record, gone)
    StoryTag.create!(story: record, account: gone)
    StoryAudienceEntry.create!(account: author, target_account: gone, list_type: :hidden)
    orphan = Fabricate(:story, account: gone)
    Account.where(id: gone.id).delete_all

    subject.perform

    expect(StoryAudienceEntry.where(target_account_id: gone.id)).to be_empty
    expect(StoryView.where(account_id: gone.id)).to be_empty
    expect(StoryTag.where(account_id: gone.id)).to be_empty
    expect(Story.exists?(orphan.id)).to be false
  end

  it 'goes on with the other stories when one fails' do
    failing = expire!(story)
    other = expire!(story)
    service = Furstodon::StoryPurgeService.new
    allow(Furstodon::StoryPurgeService).to receive(:new).and_return(service)
    allow(service).to receive(:call).and_call_original
    allow(service).to receive(:call).with(failing).and_raise(Seahorse::Client::NetworkingError.new(StandardError.new('down')))

    subject.perform

    expect(Story.exists?(failing.id)).to be true
    expect(Story.exists?(other.id)).to be false
  end

  it 'skips stories another run has locked' do
    record = expire!(story)
    locked = Story.none
    allow(Story).to receive(:lock).with('FOR UPDATE SKIP LOCKED').and_return(locked)
    allow(Furstodon::StoryPurgeService).to receive(:new).and_call_original

    subject.perform

    expect(Story.exists?(record.id)).to be true
    expect(Furstodon::StoryPurgeService).to_not have_received(:new)
  end

  it 'is scheduled every 10 minutes' do
    schedule = YAML.load(ERB.new(Rails.root.join('config', 'sidekiq.yml').read).result).dig(:scheduler, :schedule, 'furstodon_stories_cleanup_scheduler')

    expect(schedule).to include('every' => '10m', 'class' => 'Furstodon::StoriesCleanupWorker')
  end
end
