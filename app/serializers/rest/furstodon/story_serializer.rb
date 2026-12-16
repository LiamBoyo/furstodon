# frozen_string_literal: true

# Furstodon: one story, for a viewer already cleared by Story::Visibility.
#
# visibility and under_review go to the author only: "close friends" would
# tell a viewer that they are on the author's private list.
class REST::Furstodon::StorySerializer < ActiveModel::Serializer
  attributes :id, :kind, :caption, :description,
             :overlay_text, :overlay_text_color, :overlay_position,
             :background_color_from, :background_color_to, :background_angle,
             :created_at, :expires_at,
             :own, :seen, :tagged, :tags

  attribute :image_url, if: :image?
  attribute :image_url_expires_in, if: :image?
  attribute :media_path, if: :image?

  attribute :visibility, if: :own
  attribute :under_review, if: :own
  attribute :views_count, if: :own

  belongs_to :account, serializer: REST::AccountSerializer

  def id
    object.id.to_s
  end

  def own
    object.account_id == viewer.id
  end

  def seen
    own || object.views.exists?(account_id: viewer.id)
  end

  def tagged
    object.tags.exists?(account_id: viewer.id)
  end

  # Accounts the viewer blocks or mutes, or that block the viewer, are left out
  def tags
    accounts = Account.without_suspended.where(id: object.tags.select(:account_id)).order(:id).to_a
    hidden = accounts.map(&:id) & viewer.excluded_from_timeline_account_ids

    accounts.reject { |account| hidden.include?(account.id) }.map do |account|
      { id: account.id.to_s, username: account.username, acct: account.pretty_acct, display_name: account.display_name }
    end
  end

  # nil in proxy mode: the client then fetches media_path with its token
  def image_url
    StoriesStorage.signed_url(object.image_storage_token)
  end

  def image_url_expires_in
    StoriesStorage.url_ttl
  end

  def media_path
    "/api/v1/furstodon/stories/#{object.id}/media"
  end

  def under_review
    object.frozen_for_review?
  end

  def views_count
    StoryView.countable_for(object).count
  end

  def image?
    object.kind_image?
  end

  private

  def viewer
    current_user.account
  end
end
