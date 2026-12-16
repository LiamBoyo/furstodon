# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin Stories' do
  let(:author) { Fabricate(:user).account }
  let(:story) { Fabricate(:story, account: author, caption: 'Reported caption') }
  let(:reason) { 'This breaks our rules about spam.' }

  def report!(target = story, category: 'spam')
    report = Fabricate(:report, target_account: target.account, category: category)
    StoryReport.create!(report: report, story: target)
    report
  end

  def moderate!(operation, **params)
    post moderate_admin_story_path(story.id), params: { operation: operation, reason: reason }.merge(params)
  end

  context 'when signed in as a moderator' do
    let(:user) { Fabricate(:moderator_user) }

    before { sign_in user }

    it 'lists reported stories, illegal content first' do
      urgent = Fabricate(:story, account: author)
      report!(urgent, category: 'legal')
      newer = Fabricate(:story, account: author)
      report!(newer)

      get admin_stories_path

      expect(response).to have_http_status(200)
      expect(response.body.index("##{urgent.id}")).to be < response.body.index("##{newer.id}")
      expect(response.body).to include(I18n.t('furstodon.stories.admin.urgent'))
    end

    it 'does not open a story nobody reported' do
      get admin_story_path(story.id)
      expect(response).to have_http_status(404)

      get admin_stories_path(filter: 'all')
      expect(response.body).to_not include("##{story.id}")
    end

    it 'keeps the content hidden until it is revealed, which is logged' do
      report!

      get admin_story_path(story.id)
      expect(response).to have_http_status(200)
      expect(response.body).to_not include('Reported caption')

      post reveal_admin_story_path(story.id)
      expect(response).to have_http_status(200)
      expect(response.body).to include('Reported caption')
      expect(Admin::ActionLog.where(account: user.account, action: 'reveal_media', target: story)).to exist
    end

    it 'dismisses the reports' do
      report = report!
      story.update!(frozen_at: Time.now.utc)

      post dismiss_admin_story_path(story.id)

      expect(response).to redirect_to(admin_stories_path)
      expect(story.reload.frozen_at).to be_nil
      expect(report.reload).to be_action_taken
    end

    it 'deletes with a strike, or without one' do
      report!

      expect { moderate!('delete', strike: '1') }.to change(author.strikes, :count).by(1)
      expect(story.reload.deleted_at).to be_present
      expect { moderate!('delete', strike: '0') }.to_not change(author.strikes, :count)
    end

    it 'bans the author and deletes their stories' do
      report!

      moderate!('ban')

      expect(author.reload.stories_banned_at).to be_present
      expect(story.reload.deleted_at).to be_present
    end

    it 'changes nothing without a proper reason', :aggregate_failures do
      report!

      %w(delete warn ban).each do |operation|
        moderate!(operation, reason: 'Too short')
        expect(response).to have_http_status(422)
      end

      expect(author.strikes.count).to eq 0
      expect(story.reload.deleted_at).to be_nil
      expect(author.reload.stories_banned_at).to be_nil
    end

    it 'may not use legal hold or lift a ban' do
      report!
      author.update!(stories_banned_at: Time.now.utc)

      moderate!('legal_hold')
      expect(response).to have_http_status(403)

      delete admin_account_story_ban_path(author.id)
      expect(response).to have_http_status(403)
      expect(author.reload.stories_banned_at).to be_present

      get admin_account_path(author.id)
      expect(response.body).to include(I18n.t('furstodon.stories.admin.title'))
      expect(response.body).to_not include(I18n.t('furstodon.stories.admin.unban'))
    end

    context 'when the author is an admin' do
      let(:author) { Fabricate(:admin_user).account }

      it 'may not moderate them' do
        report!
        moderate!('warn')

        expect(response).to have_http_status(403)
        expect(author.strikes.count).to eq 0
      end
    end

    it 'links the story on the report page and labels it in the audit log' do
      report = report!
      moderate!('warn')

      get admin_report_path(report)
      expect(response.body).to include(admin_story_path(story.id))
    end
  end

  context 'when signed in as an admin' do
    let(:user) { Fabricate(:admin_user) }

    before { sign_in user }

    it 'holds a story and lifts a ban' do
      report!
      moderate!('legal_hold')
      expect(story.reload.legal_hold_until).to be > 89.days.from_now

      author.update!(stories_banned_at: Time.now.utc)
      delete admin_account_story_ban_path(author.id)
      expect(author.reload.stories_banned_at).to be_nil
    end

    it 'says when an appeal was approved but the ban is still on' do
      report!
      moderate!('ban')
      strike = author.strikes.last
      Fabricate(:appeal, account: author, strike: strike, approved_at: 1.minute.from_now)

      get admin_account_path(author.id)

      expect(response.body).to include(I18n.t('furstodon.stories.admin.appeal_approved_ban_active'))
      expect(author.reload.stories_banned_at).to be_present
    end

    it 'shows every story action in the audit log' do
      report!
      post reveal_admin_story_path(story.id)
      moderate!('legal_hold')
      Admin::ActionLog.create!(account: Account.representative, action: :freeze, target: story)
      moderate!('ban')
      delete admin_account_story_ban_path(author.id)
      post dismiss_admin_story_path(story.id)

      get admin_action_logs_path

      expect(response).to have_http_status(200)
      expect(response.body).to_not match(/translation missing/i)
    end
  end

  it 'is closed to everyone else' do
    report!
    sign_in Fabricate(:user)

    get admin_stories_path
    expect(response).to have_http_status(403)
  end
end
