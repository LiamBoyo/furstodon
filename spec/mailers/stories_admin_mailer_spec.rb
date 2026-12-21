# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StoriesAdminMailer do
  let(:recipient) { Fabricate(:user, locale: :en).account }
  let(:story) { Fabricate(:story, caption: 'Story text') }

  it 'marks reports of illegal content as urgent, without any content' do
    report = Fabricate(:report, target_account: story.account, category: 'legal', comment: 'Details')
    mail = described_class.with(recipient: recipient).urgent_report(report, story)

    expect(mail.subject).to start_with('[URGENT]')
    expect(mail['Importance'].value).to eq 'high'
    expect(mail.body.to_s).to include(admin_story_url(story.id))
    expect(mail.body.to_s).to_not match(/Story text|Details/)
  end

  it 'tells about a frozen story' do
    mail = described_class.with(recipient: recipient).story_frozen(story)

    expect(mail.subject).to include(story.id.to_s)
    expect(mail.body.to_s).to include(admin_story_url(story.id))
  end
end
