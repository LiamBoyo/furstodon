# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Furstodon::Stories' do
  include_context 'with API authentication', oauth_scopes: 'read write'
  include_context 'with stories enabled'

  let(:account) { user.account }
  let(:author) { Fabricate(:account) }
  let(:story) { Fabricate(:story, account: author) }

  before { account.follow!(author) }

  describe 'POST /api/v1/furstodon/stories' do
    let(:text_params) { { kind: 'text', caption: 'Hi', background_color_from: '#112233' } }

    it 'posts a text story and answers with the remaining daily limit' do
      expect { post '/api/v1/furstodon/stories', headers: headers, params: text_params }.to change(Story, :count).by(1)

      expect(response).to have_http_status(200)
      expect(response.headers).to include('X-RateLimit-Limit' => '10', 'X-RateLimit-Remaining' => '9')
      expect(response.headers['Cache-Control']).to include('no-store')
      expect(response.parsed_body).to include('kind' => 'text', 'caption' => 'Hi', 'visibility' => 'followers', 'own' => true)
    end

    it 'posts an image story', :attachment_processing, :furstodon_story_files do
      post '/api/v1/furstodon/stories', headers: headers, params: { kind: 'image', image: fixture_file_upload('600x400.jpeg', 'image/jpeg') }

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to include('kind' => 'image', 'image_url' => nil, 'media_path' => "/api/v1/furstodon/stories/#{Story.last.id}/media")

      get response.parsed_body['media_path'], headers: headers
      expect(response).to have_http_status(200)
      expect(response.media_type).to eq 'image/jpeg'
      expect(response.headers['Cache-Control']).to include('no-store')
    end

    it 'answers 422 with details and gives the limit back on invalid input' do
      post '/api/v1/furstodon/stories', headers: headers, params: text_params.merge(background_color_from: 'red; x')

      expect(response).to have_http_status(422)
      expect(response.parsed_body['details']).to have_key('background_color_from')
      expect(response.headers['X-RateLimit-Remaining']).to eq '10'
    end

    it 'refuses a public story from an unverified account' do
      post '/api/v1/furstodon/stories', headers: headers, params: text_params.merge(visibility: 'public')

      expect(response).to have_http_status(422)
      expect(response.parsed_body['details']['visibility'].first['error']).to eq 'ERR_NOT_VERIFIED'
    end

    it 'does not say which tagged account was refused' do
      stranger = Fabricate(:account)

      post '/api/v1/furstodon/stories', headers: headers, params: text_params.merge(tag_account_ids: [stranger.id])

      expect(response).to have_http_status(422)
      expect(response.parsed_body['details'].keys).to eq ['tags']
      expect(response.body).to_not include(stranger.username)
    end

    it 'answers 429 over the daily limit' do
      ClimateControl.modify(FURSTODON_STORIES_DAILY_LIMIT: '1') do
        2.times { post '/api/v1/furstodon/stories', headers: headers, params: text_params }
      end

      expect(response).to have_http_status(429)
      expect(response.headers['X-RateLimit-Remaining']).to eq '0'
      expect(account.reload).to have_attributes(id: account.id)
      expect(Story.where(account: account).count).to eq 1
    end

    it 'answers 403 to an account banned from stories' do
      account.update!(stories_banned_at: Time.now.utc)

      post '/api/v1/furstodon/stories', headers: headers, params: text_params

      expect(response).to have_http_status(403)
    end
  end

  describe 'GET /api/v1/furstodon/stories/:id' do
    it 'shows a story with the tagged accounts' do
      tagged = Fabricate(:account)
      tagged.follow!(author)
      StoryTag.create!(story: story, account: tagged)

      get "/api/v1/furstodon/stories/#{story.id}", headers: headers

      expect(response).to have_http_status(200)
      expect(response.parsed_body).to include('id' => story.id.to_s, 'own' => false, 'seen' => false, 'tagged' => false)
      expect(response.parsed_body['tags'].pluck('id')).to eq [tagged.id.to_s]
    end

    it 'shows authors that their frozen story is under review' do
      own = Fabricate(:story, account: account, frozen_at: Time.now.utc)

      get "/api/v1/furstodon/stories/#{own.id}", headers: headers

      expect(response.parsed_body).to include('under_review' => true, 'visibility' => 'followers', 'views_count' => 0)
    end
  end

  describe 'GET /api/v1/furstodon/stories/tray' do
    it 'keeps followed, discovered and own stories apart' do
      verified = Fabricate(:account, badge_level: 1)
      discovered = Fabricate(:story, account: verified, visibility: 'public')
      own = Fabricate(:story, account: account)
      story

      get '/api/v1/furstodon/stories/tray', headers: headers

      body = response.parsed_body
      expect(response).to have_http_status(200)
      expect(body['following'].flat_map { |group| group['stories'].pluck('id') }).to eq [story.id.to_s]
      expect(body['discover'].flat_map { |group| group['stories'].pluck('id') }).to eq [discovered.id.to_s]
      expect(body['own']['stories'].pluck('id')).to eq [own.id.to_s]
      expect(body['own']).to include('can_post' => true, 'can_post_public' => false, 'remaining' => 10)
    end

    it 'leaves discover empty when the user turned it off' do
      Fabricate(:story, account: Fabricate(:account, badge_level: 1), visibility: 'public')
      user.settings['stories.show_discovery'] = false
      user.save!

      get '/api/v1/furstodon/stories/tray', headers: headers

      expect(response.parsed_body['discover']).to eq []
    end
  end

  describe 'GET /api/v1/furstodon/stories/:id/media' do
    it 'redirects to the signed URL without leaving a trace of it' do
      image_story = Fabricate(:story, account: author)
      image_story.update_columns(kind: 0, image_storage_token: 'token')
      allow(StoriesStorage).to receive(:signed_url).with('token').and_return('https://store.example/stories/token.jpg?X-Amz-Expires=60')

      get "/api/v1/furstodon/stories/#{image_story.id}/media", headers: headers

      expect(response).to redirect_to('https://store.example/stories/token.jpg?X-Amz-Expires=60')
      expect(response.headers['Cache-Control']).to include('no-store')
      expect(response.headers['Referrer-Policy']).to eq 'no-referrer'
    end

    it 'answers 404 for a text story' do
      get "/api/v1/furstodon/stories/#{story.id}/media", headers: headers

      expect(response).to have_http_status(404)
    end
  end

  describe 'DELETE /api/v1/furstodon/stories/:id' do
    it 'deletes an own story' do
      own = Fabricate(:story, account: account)

      delete "/api/v1/furstodon/stories/#{own.id}", headers: headers

      expect(response).to have_http_status(200)
      expect(Story.accessible_by(account)).to_not exist(own.id)
    end

    it "answers 404 for someone else's story" do
      delete "/api/v1/furstodon/stories/#{story.id}", headers: headers

      expect(response).to have_http_status(404)
      expect(story.reload.deleted_at).to be_nil
    end
  end

  describe 'views' do
    it 'records one view and shows it to the author only' do
      2.times { post "/api/v1/furstodon/stories/#{story.id}/view", headers: headers }
      expect(response).to have_http_status(200)
      expect(story.views.pluck(:account_id)).to eq [account.id]

      get "/api/v1/furstodon/stories/#{story.id}/viewers", headers: headers
      expect(response).to have_http_status(404)
    end

    it 'leaves blocked and suspended viewers out of the list and the count' do
      own = Fabricate(:story, account: account)
      seen, blocked, blocking, suspended = Fabricate.times(4, :account)
      [seen, blocked, blocking, suspended].each { |viewer| StoryView.record!(own, viewer) }
      account.block!(blocked)
      blocking.block!(account)
      suspended.suspend!

      get "/api/v1/furstodon/stories/#{own.id}/viewers", headers: headers

      expect(response.parsed_body['count']).to eq 1
      expect(response.parsed_body['accounts'].pluck('id')).to eq [seen.id.to_s]
    end
  end

  describe 'POST /api/v1/furstodon/stories/:id/report' do
    it 'files one report that is never forwarded' do
      2.times { post "/api/v1/furstodon/stories/#{story.id}/report", headers: headers, params: { category: 'spam', comment: 'Ads' } }

      expect(response).to have_http_status(200)
      expect(Report.where(account: account).sole).to have_attributes(target_account_id: author.id, category: 'spam', forwarded: false)
    end

    it 'answers 422 for an unknown category' do
      post "/api/v1/furstodon/stories/#{story.id}/report", headers: headers, params: { category: 'nope' }

      expect(response).to have_http_status(422)
      expect(Report.count).to eq 0
    end
  end

  describe 'DELETE /api/v1/furstodon/stories/:id/tags/me' do
    it 'removes only the own tag' do
      other = Fabricate(:account)
      other.follow!(author)
      [account, other].each { |tagged| StoryTag.create!(story: story, account: tagged) }

      delete "/api/v1/furstodon/stories/#{story.id}/tags/me", headers: headers

      expect(response).to have_http_status(200)
      expect(story.tags.pluck(:account_id)).to eq [other.id]
    end
  end

  describe 'token scopes' do
    let(:scopes) { 'read' }

    it 'refuses writes with a read token' do
      post '/api/v1/furstodon/stories', headers: headers, params: { kind: 'text' }
      expect(response).to have_http_status(403)

      post "/api/v1/furstodon/stories/#{story.id}/view", headers: headers
      expect(response).to have_http_status(403)
    end
  end
end
