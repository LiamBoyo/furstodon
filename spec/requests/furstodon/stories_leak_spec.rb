# frozen_string_literal: true

require 'rails_helper'

# Furstodon: nobody gets a story, or learns that it exists, without
# Story.visible_to letting them; and nobody gets any story at all while the
# feature is off for them.
RSpec.describe 'Stories leaks' do
  include_context 'with API authentication', oauth_scopes: 'read write'

  let(:account) { user.account }
  let(:author) { Fabricate(:account) }
  let(:story) { Fabricate(:story, account: author, visibility: visibility) }
  let(:visibility) { 'followers' }

  def story_requests
    base = "/api/v1/furstodon/stories/#{story.id}"

    {
      'show' => [:get, base],
      'media' => [:get, "#{base}/media"],
      'delete' => [:delete, base],
      'view' => [:post, "#{base}/view"],
      'viewers' => [:get, "#{base}/viewers"],
      'report' => [:post, "#{base}/report"],
      'tags/me' => [:delete, "#{base}/tags/me"],
    }
  end

  def other_requests
    lists = '/api/v1/furstodon/stories/lists/close_friends'

    {
      'tray' => [:get, '/api/v1/furstodon/stories/tray'],
      'create' => [:post, '/api/v1/furstodon/stories'],
      'list' => [:get, "#{lists}/accounts"],
      'list add' => [:post, "#{lists}/accounts"],
      'list remove' => [:delete, "#{lists}/accounts/#{author.id}"],
      'candidates' => [:get, "#{lists}/candidates"],
      'summary' => [:get, "#{lists}/summary"],
    }
  end

  def statuses_of(requests)
    requests.transform_values do |(verb, path)|
      public_send(verb, path, headers: headers)
      response.status
    end
  end

  def tray_ids
    get '/api/v1/furstodon/stories/tray', headers: headers
    %w(following discover).flat_map { |section| response.parsed_body[section] }.flat_map { |group| group['stories'].pluck('id') }
  end

  shared_examples 'an unreachable story' do
    it 'answers 404 everywhere and stays out of the tray' do
      expect(statuses_of(story_requests).values.uniq).to eq [404]
      expect(tray_ids).to eq []
      expect(Report.count + StoryView.count).to eq 0
      expect(story.reload.deleted_at).to be_nil
    end
  end

  context 'when stories are on' do
    include_context 'with stories enabled'

    context 'without following' do
      it_behaves_like 'an unreachable story'
    end

    context 'when following but not a close friend' do
      let(:visibility) { 'close_friends' }

      before { account.follow!(author) }

      it_behaves_like 'an unreachable story'
    end

    context 'when hidden by the author' do
      before do
        account.follow!(author)
        StoryAudienceEntry.create!(account: author, target_account: account, list_type: :hidden)
      end

      it_behaves_like 'an unreachable story'
    end

    context 'when the story is frozen' do
      before do
        account.follow!(author)
        story.update!(frozen_at: Time.now.utc)
      end

      it_behaves_like 'an unreachable story'
    end

    context 'when the story has expired' do
      before do
        account.follow!(author)
        story.update!(expires_at: 1.minute.ago)
      end

      it_behaves_like 'an unreachable story'
    end

    context 'when the viewer can see a close friends story' do
      let(:visibility) { 'close_friends' }

      before do
        account.follow!(author)
        StoryAudienceEntry.create!(account: author, target_account: account, list_type: :close_friends)
      end

      it 'does not tell them about the list' do
        get "/api/v1/furstodon/stories/#{story.id}", headers: headers

        expect(response).to have_http_status(200)
        expect(response.parsed_body.keys).to_not include('visibility', 'under_review', 'views_count')
        expect(response.body).to_not include('close_friends')

        get '/api/v1/furstodon/stories/tray', headers: headers
        expect(response.body).to_not include('close_friends')
      end
    end

    it 'refuses requests without a token' do
      get "/api/v1/furstodon/stories/#{story.id}"
      expect(response).to have_http_status(401)
    end

    it 'never federates a story or a report' do
      account.follow!(author)

      post '/api/v1/furstodon/stories', headers: headers, params: { kind: 'text', caption: 'Hi', background_color_from: '#112233' }
      post "/api/v1/furstodon/stories/#{story.id}/report", headers: headers

      expect(ActivityPub::DeliveryWorker).to_not have_enqueued_sidekiq_job
      expect(Report.sole.forwarded).to be false
    end
  end

  context 'when stories are off' do
    include_context 'with stories enabled', mode: 'false'

    it 'answers 404 everywhere' do
      account.follow!(author)

      expect(statuses_of(story_requests.merge(other_requests)).values.uniq).to eq [404]
    end
  end

  context 'when stories are for admins only' do
    include_context 'with stories enabled', mode: 'admins'

    before { account.follow!(author) }

    it 'answers 404 everywhere to everyone else' do
      expect(statuses_of(story_requests.merge(other_requests)).values.uniq).to eq [404]
    end

    context 'with an admin' do
      let(:user) { Fabricate(:admin_user) }

      it 'shows stories' do
        get "/api/v1/furstodon/stories/#{story.id}", headers: headers
        expect(response).to have_http_status(200)
        expect(tray_ids).to eq [story.id.to_s]
      end
    end
  end
end
