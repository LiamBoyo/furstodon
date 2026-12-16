# frozen_string_literal: true

# Furstodon: a story's image, for clients that can send their token. The web
# UI uses the signed image_url of the story instead, except in proxy mode.
class Api::V1::Furstodon::Stories::MediaController < Api::BaseController
  include StoriesApiConcern

  before_action -> { doorkeeper_authorize! :read }
  before_action :require_user!
  before_action :require_stories!
  before_action :set_accessible_story

  def show
    raise ActiveRecord::RecordNotFound unless @story.kind_image?

    response.headers['Referrer-Policy'] = 'no-referrer'
    signed_url = StoriesStorage.signed_url(@story.image_storage_token)

    if signed_url
      redirect_to signed_url, allow_other_host: true, status: 302
    else
      send_media
    end
  end

  private

  def send_media
    data = StoriesStorage.read_media(@story.image_storage_token)
    raise ActiveRecord::RecordNotFound if data.nil?

    response.headers['X-Content-Type-Options'] = 'nosniff'
    send_data data, type: 'image/jpeg', disposition: 'inline'
    # send_data sets its own
    response.headers['Cache-Control'] = 'private, no-store'
  end
end
