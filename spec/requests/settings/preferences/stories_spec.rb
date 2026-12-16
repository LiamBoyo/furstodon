# frozen_string_literal: true

require 'rails_helper'

# Furstodon: the stories part of the "Other" preferences
RSpec.describe 'Stories preferences' do
  let(:user) { Fabricate(:user) }

  before { sign_in user }

  context 'with stories on' do
    include_context 'with stories enabled'

    it 'turns discovery off and links to the story lists' do
      get settings_preferences_other_path
      expect(response.body).to include(I18n.t('furstodon.stories.settings.show_discovery'), '/stories/lists')

      put settings_preferences_other_path, params: { user: { settings_attributes: { 'stories.show_discovery': '0' } } }
      expect(user.reload.settings['stories.show_discovery']).to be false
    end
  end

  context 'with stories off' do
    include_context 'with stories enabled', mode: 'false'

    it 'shows nothing of it' do
      get settings_preferences_other_path

      expect(response.body).to_not include(I18n.t('furstodon.stories.settings.show_discovery'))
    end
  end

  it 'serves the stories pages of the web UI' do
    %w(/stories/new /stories/lists /stories/123).each do |path|
      get path
      expect(response).to have_http_status(200)
    end
  end
end
