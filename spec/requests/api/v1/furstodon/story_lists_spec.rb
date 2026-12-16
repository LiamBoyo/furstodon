# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Furstodon::StoryLists' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with stories enabled'

  let(:account) { user.account }
  let(:follower) { Fabricate(:account, username: 'foxy') }
  let(:stranger) { Fabricate(:account) }
  let(:base) { '/api/v1/furstodon/stories/lists' }

  before { follower.follow!(account) }

  it 'adds followers to close friends and refuses anyone else' do
    post "#{base}/close_friends/accounts", headers: headers, params: { account_id: follower.id }
    expect(response).to have_http_status(200)
    expect(response.parsed_body).to include('following' => true)

    post "#{base}/close_friends/accounts", headers: headers, params: { account_id: stranger.id }
    expect(response).to have_http_status(422)
    expect(StoryAudienceEntry.close_friends.pluck(:target_account_id)).to eq [follower.id]
  end

  it 'marks close friends who no longer follow' do
    post "#{base}/close_friends/accounts", headers: headers, params: { account_id: follower.id }
    follower.unfollow!(account)

    get "#{base}/close_friends/accounts", headers: headers
    expect(response.parsed_body).to include('limit' => 150)
    expect(response.parsed_body['accounts'].sole).to include('following' => false)

    get "#{base}/close_friends/summary", headers: headers
    expect(response.parsed_body).to include('count' => 1, 'following_count' => 0)
  end

  it 'takes a hidden account off close friends' do
    post "#{base}/close_friends/accounts", headers: headers, params: { account_id: follower.id }
    post "#{base}/hidden/accounts", headers: headers, params: { account_id: follower.id }

    expect(response).to have_http_status(200)
    expect(StoryAudienceEntry.where(account: account).pluck(:list_type)).to eq ['hidden']
  end

  it 'removes an account from the own list only' do
    entry = StoryAudienceEntry.create!(account: stranger, target_account: follower, list_type: :hidden)

    delete "#{base}/hidden/accounts/#{follower.id}", headers: headers

    expect(response).to have_http_status(200)
    expect(StoryAudienceEntry).to exist(entry.id)
  end

  it 'offers only followers that are not listed yet' do
    listed = Fabricate(:account)
    listed.follow!(account)
    StoryAudienceEntry.create!(account: account, target_account: listed, list_type: :close_friends)
    stranger

    get "#{base}/close_friends/candidates", headers: headers
    expect(response.parsed_body.pluck('id')).to eq [follower.id.to_s]

    get "#{base}/close_friends/candidates", headers: headers, params: { q: '100%' }
    expect(response.parsed_body).to eq []

    get "#{base}/hidden/candidates", headers: headers
    expect(response).to have_http_status(404)
  end
end
