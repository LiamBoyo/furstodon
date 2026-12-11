# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Furstodon::StoryModerationService do
  let(:moderator) { Fabricate(:moderator_user).account }
  let(:admin) { Fabricate(:admin_user).account }
  let(:author) { Fabricate(:user).account }
  let(:story) { Fabricate(:story, account: author, frozen_at: Time.now.utc, retained_until: 5.days.from_now) }
  let(:reason) { 'Harassment of another member, rule 2' }
  let!(:report) { Fabricate(:report, target_account: author).tap { |r| StoryReport.create!(report: r, story: story) } }

  def service(account = moderator)
    described_class.new(account)
  end

  before do
    allow(UserMailer).to receive(:warning).and_call_original
    allow(LocalNotificationWorker).to receive(:perform_async)
  end

  describe '#dismiss!' do
    it 'unfreezes, ends retention, resolves the reports and logs it' do
      freeze_time do
        service.dismiss!(story)

        expect(story.reload).to have_attributes(frozen_at: nil, retained_until: nil, reviewed_at: Time.now.utc)
      end
      expect(report.reload).to be_action_taken
      expect(Admin::ActionLog.where(action: 'unfreeze_story', target: story, account: moderator)).to exist
      expect(author.strikes).to be_empty
    end
  end

  describe '#delete!' do
    it 'hides the story for good, keeps the media for retention and strikes the author' do
      service.delete!(story, reason: reason)

      expect(story.reload.deleted_at).to be_present
      expect(story.retained_until).to be > Time.now.utc
      expect(author.strikes.last).to have_attributes(action: 'none', text: reason, report: report, account: moderator)
      expect(UserMailer).to have_received(:warning)
      expect(LocalNotificationWorker).to have_received(:perform_async).with(author.id, author.strikes.last.id, 'AccountWarning', 'moderation_warning')
      expect(Admin::ActionLog.where(action: 'destroy_story', target: story)).to exist
      expect(report.reload).to be_action_taken
    end

    it 'can skip the strike' do
      service.delete!(story, reason: reason, strike: false)

      expect(author.strikes).to be_empty
    end
  end

  describe '#warn!' do
    it 'strikes the author with the reason' do
      service.warn!(story, reason: reason)

      expect(author.strikes.last.text).to eq reason
      expect(story.reload.deleted_at).to be_nil
    end
  end

  describe '#ban!' do
    it 'bans the account from stories, deletes its stories and strikes it' do
      other = Fabricate(:story, account: author)

      service.ban!(author, reason: reason, story: story)

      expect(author.reload.stories_banned_at).to be_present
      expect(Story.where(id: [story.id, other.id]).pluck(:deleted_at)).to all(be_present)
      expect(author.strikes.last.text).to eq reason
      expect(Admin::ActionLog.where(action: 'ban_stories', target: author)).to exist
    end
  end

  describe 'reasons' do
    it 'refuses warnings, deletes and bans without a real reason, changing nothing' do
      ['', '   ', 'too short reason'].each do |short|
        expect { service.warn!(story, reason: short) }.to raise_error(described_class::ReasonMissingError)
        expect { service.delete!(story, reason: short) }.to raise_error(described_class::ReasonMissingError)
        expect { service.ban!(author, reason: short) }.to raise_error(described_class::ReasonMissingError)
      end

      expect(author.strikes).to be_empty
      expect(Admin::ActionLog.count).to eq 0
      expect(story.reload.deleted_at).to be_nil
      expect(author.reload.stories_banned_at).to be_nil
    end
  end

  describe 'permissions' do
    it 'refuses accounts without manage_reports' do
      expect { service(Fabricate(:user).account).dismiss!(story) }.to raise_error(Mastodon::NotPermittedError)
    end

    it 'lets only admins lift a stories ban' do
      author.update!(stories_banned_at: Time.now.utc)

      expect { service.unban!(author) }.to raise_error(Mastodon::NotPermittedError)
      expect(author.reload.stories_banned_at).to be_present

      service(admin).unban!(author)
      expect(author.reload.stories_banned_at).to be_nil
      expect(Admin::ActionLog.where(action: 'unban_stories', target: author, account: admin)).to exist
    end

    it 'lets only admins put a story under legal hold' do
      expect { service.legal_hold!(story, reason: reason) }.to raise_error(Mastodon::NotPermittedError)
    end
  end

  describe '#legal_hold!' do
    it 'holds the story for at most 90 days and logs the reason' do
      freeze_time do
        service(admin).legal_hold!(story, reason: reason, days: 365)

        expect(story.reload.legal_hold_until).to eq 90.days.from_now
      end
      log = Admin::ActionLog.find_by(action: 'legal_hold_story', target: story)
      expect(log.recorded_changes).to eq('days' => 90, 'reason' => reason)
    end

    it 'copies the image under the hold prefix', :attachment_processing do
      image_story = Fabricate(:image_story, account: author)

      service(admin).legal_hold!(image_story, reason: reason)

      expect(File.exist?(File.join(StoriesStorage.filesystem_root, StoriesStorage.object_key(image_story.image_storage_token, prefix: 'hold')))).to be true
    ensure
      FileUtils.rm_rf(StoriesStorage.filesystem_root)
    end
  end
end
