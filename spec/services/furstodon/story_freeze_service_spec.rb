# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::StoryFreezeService do
  subject { described_class.new }

  let(:story) { Fabricate(:story) }

  def eligible_reporter(**account_attributes)
    user = Fabricate(:user, account_attributes: { created_at: 8.days.ago, **account_attributes })
    AccountStat.find_or_create_by!(account: user.account).update!(statuses_count: 5)
    user.account
  end

  def report!(account, created_at: Time.now.utc)
    report = Fabricate(:report, account: account, target_account: story.account, created_at: created_at)
    StoryReport.create!(report: report, story: story)
    report
  end

  it 'mails moderators once, when the story is frozen', :inline_jobs do
    moderator = Fabricate(:moderator_user)
    3.times { report!(eligible_reporter) }

    emails = capture_emails { 2.times { subject.call(story) } }

    expect(emails.sole.to).to eq [moderator.email]
  end

  it 'freezes a story after three different eligible reporters and logs it' do
    2.times { report!(eligible_reporter) }
    expect(subject.call(story)).to be false
    expect(story.reload.frozen_at).to be_nil

    report!(eligible_reporter)
    expect(subject.call(story)).to be true
    expect(story.reload.frozen_at).to be_present
    expect(Admin::ActionLog.where(action: 'freeze', target: story)).to exist
  end

  it 'counts each reporter once' do
    reporter = eligible_reporter
    3.times { report!(reporter) }

    expect(subject.call(story)).to be false
  end

  it 'counts only reports since the last review' do
    3.times { report!(eligible_reporter, created_at: 2.hours.ago) }
    story.update!(reviewed_at: 1.hour.ago)

    expect(subject.call(story)).to be false

    3.times { report!(eligible_reporter) }
    expect(subject.call(story)).to be true
  end

  it 'ignores reporters that are too new, inactive, unconfirmed, unapproved or limited' do
    young = eligible_reporter(created_at: 2.days.ago)
    quiet = eligible_reporter.tap { |account| account.account_stat.update!(statuses_count: 4) }
    unconfirmed = eligible_reporter.tap { |account| account.user.update!(confirmed_at: nil) }
    unapproved = eligible_reporter.tap { |account| account.user.update!(approved: false) }
    disabled = eligible_reporter.tap { |account| account.user.update!(disabled: true) }
    silenced = eligible_reporter(silenced_at: Time.now.utc)
    banned = eligible_reporter(stories_banned_at: Time.now.utc)

    [young, quiet, unconfirmed, unapproved, disabled, silenced, banned].each { |account| report!(account) }

    expect(described_class.eligible_reporter_count(story)).to eq 0
    expect(subject.call(story)).to be false
  end

  it 'reads its thresholds from the environment' do
    ClimateControl.modify(FURSTODON_STORIES_FREEZE_THRESHOLD: '1') do
      report!(eligible_reporter)

      expect(subject.call(story)).to be true
    end
  end

  it 'leaves frozen and deleted stories alone' do
    3.times { report!(eligible_reporter) }
    story.update!(deleted_at: Time.now.utc)

    expect(subject.call(story)).to be false
    expect(Admin::ActionLog.where(action: 'freeze')).to_not exist
  end
end
