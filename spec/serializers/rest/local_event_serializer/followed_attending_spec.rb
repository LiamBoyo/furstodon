# frozen_string_literal: true

require 'rails_helper'

RSpec.describe REST::LocalEventSerializer, '#followed_attending' do
  include_context 'with local events enabled'

  let(:viewer) { Fabricate(:user).account }
  let(:event) { Fabricate(:local_event) }

  def serialize(options)
    serialized_record_json(event, described_class, options: { scope: viewer.user, scope_name: :current_user, **options })
  end

  def summaries
    { followed_attending: LocalEventFollowedAttending.new(viewer).summaries([event]) }
  end

  def attend(status)
    account = Fabricate(:account, username: "fox#{status}")
    viewer.follow!(account)
    Fabricate(:local_event_participation, local_event: event, account: account, status: status)
    account
  end

  it 'gives the counts and the sample accounts with their status' do
    going = attend('going')
    attend('interested')

    expect(serialize(summaries)['followed_attending']).to include(
      'going_count' => 1,
      'interested_count' => 1,
      'accounts' => [
        a_hash_including('status' => 'going', 'account' => a_hash_including('id' => going.id.to_s)),
        a_hash_including('status' => 'interested', 'account' => a_hash_including('username' => 'foxinterested')),
      ]
    )
  end

  it 'is null when no followed account takes part' do
    expect(serialize(summaries)).to include('followed_attending' => nil)
  end

  it 'is left out when the option is not given' do
    expect(serialize({})).to_not have_key('followed_attending')
  end
end
