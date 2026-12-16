# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::ReportStoryService do
  subject { described_class.new }

  let(:author) { Fabricate(:account) }
  let(:story) { Fabricate(:story, account: author) }
  let(:reporter) { Fabricate(:account).tap { |account| account.follow!(author) } }
  let!(:moderator) { Fabricate(:moderator_user) }

  before do
    allow(LocalNotificationWorker).to receive(:perform_async)
  end

  it 'files an unforwarded report linked to the story and notifies moderators' do
    report = nil

    freeze_time do
      report = subject.call(reporter, story, category: 'spam', comment: 'Bad story')

      expect(story.reload.retained_until).to eq 7.days.from_now
    end

    expect(report).to have_attributes(account: reporter, target_account: author, category: 'spam', comment: 'Bad story', forwarded: false, status_ids: [])
    expect(report.story_reports.map(&:story)).to eq [story]
    expect(LocalNotificationWorker).to have_received(:perform_async).with(moderator.account_id, report.id, 'Report', 'admin.report')
  end

  it 'never delivers anything over ActivityPub' do
    allow(ActivityPub::DeliveryWorker).to receive(:perform_async)

    subject.call(reporter, story)

    expect(ActivityPub::DeliveryWorker).to_not have_received(:perform_async)
  end

  it 'only lets accounts that can see the story report it' do
    expect { subject.call(Fabricate(:account), story) }.to raise_error(ActiveRecord::RecordNotFound)
    expect { subject.call(author, story) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(Report.count).to eq 0
  end

  it 'files one report per reporter and story' do
    first = subject.call(reporter, story)

    expect(described_class.new.call(reporter, story)).to eq first
    expect(Report.count).to eq 1
  end

  it 'extends retention from the latest report' do
    travel_to 2.hours.ago do
      subject.call(reporter, story)
    end
    other = Fabricate(:account).tap { |account| account.follow!(author) }

    freeze_time do
      described_class.new.call(other, story)

      expect(story.reload.retained_until).to eq 7.days.from_now
    end
  end

  it 'caps the comment length' do
    report = subject.call(reporter, story, comment: 'a' * 2_000)

    expect(report.comment.length).to eq 1_000
  end

  it 'mails moderators an urgent notice about illegal content', :inline_jobs do
    moderator = Fabricate(:moderator_user)
    moderator.settings['notification_emails.report'] = true
    moderator.save!

    emails = capture_emails { subject.call(reporter, story, category: 'legal') }

    expect(emails.sole).to have_attributes(to: [moderator.email], subject: start_with('[URGENT]'))
  end

  it 'rate-limits reports and gives the slot back on failure' do
    ClimateControl.modify(FURSTODON_STORIES_REPORT_LIMIT: '1') do
      expect { subject.call(reporter, story, category: 'violation', rule_ids: [0]) }.to raise_error(ActiveRecord::RecordInvalid)

      subject.call(reporter, story)
      expect { described_class.new.call(reporter, Fabricate(:story, account: author)) }.to raise_error(Mastodon::RateLimitExceededError)
    end
  end

  describe 'notifying moderators' do
    before { Fabricate(:report, target_account: author) }

    it 'skips the notice while the author already has open reports' do
      subject.call(reporter, story, category: 'other')

      expect(LocalNotificationWorker).to_not have_received(:perform_async)
    end

    it 'always sends it for legal reports' do
      report = subject.call(reporter, story, category: 'legal')

      expect(LocalNotificationWorker).to have_received(:perform_async).with(moderator.account_id, report.id, 'Report', 'admin.report')
    end
  end

  it 'freezes the story once enough eligible accounts reported it' do
    ClimateControl.modify(FURSTODON_STORIES_FREEZE_THRESHOLD: '1') do
      allow(Furstodon::StoryFreezeService).to receive(:eligible_reporter_count).and_return(1)

      subject.call(reporter, story)

      expect(story.reload.frozen_at).to be_present
    end
  end
end
