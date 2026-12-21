# frozen_string_literal: true

# Furstodon: the current account's name tag ("🔜 MFF" after the display name).
#
#   PUT { local_event_id }          take the tag from an event the account
#                                   marked as "interested" or "going"
#   PUT { text, expires_at }        a custom plain-text tag, without a link;
#                                   expires_at is optional
#   DELETE                          remove the tag
#
# Deliberately not part of /api/v1/profile, whose update federates an
# ActivityPub Update: the tag is local only.
class Api::V1::NameTagsController < Api::BaseController
  before_action -> { doorkeeper_authorize! :read, :'read:accounts' }, only: :show
  before_action -> { doorkeeper_authorize! :write, :'write:accounts' }, only: [:update, :destroy]
  before_action :require_user!
  before_action :require_name_tags_feature!
  # Setting needs the feature for this user (see NameTagsFeature, "admins");
  # looking at or removing a tag set earlier does not.
  before_action :require_settable!, only: :update

  def show
    render json: serialized_name_tag
  end

  def update
    if params[:local_event_id].present?
      update_from_event
    else
      update_custom
    end
  end

  def destroy
    current_account.clear_name_tag!

    render json: serialized_name_tag
  end

  private

  def update_from_event
    return render_error(:events_unavailable) unless LocalEventsFeature.enabled_for?(current_user)

    event = LocalEvent.includes(:account).find(params[:local_event_id])
    raise ActiveRecord::RecordNotFound unless LocalEventPolicy.new(current_account, event).show?

    return render_error(:event_ended) if event.ended?
    return render_error(:participation_required) unless event.participations.exists?(account_id: current_account.id)
    return render_error(:short_tag_required) unless current_account.set_event_name_tag!(event)

    render json: serialized_name_tag
  end

  def update_custom
    text = LocalEvent.normalize_short_tag(params[:text])
    return render_error(:text_blank) if text.blank?
    return render_error(:text_too_long) if text.length > Account::NameTag::CUSTOM_TEXT_LENGTH_LIMIT

    expires_at = expires_at_param
    return render_error(:invalid_expiry) if expires_at == :invalid

    current_account.set_custom_name_tag!(text, expires_at: expires_at)

    render json: serialized_name_tag
  end

  # @return [Time, nil, :invalid]
  def expires_at_param
    return nil if params[:expires_at].blank?

    value = Time.zone.parse(params[:expires_at].to_s)
    return :invalid if value.nil? || value <= Time.now.utc || value > Account::NameTag::CUSTOM_EXPIRY_LIMIT.from_now

    value
  rescue ArgumentError
    :invalid
  end

  def serialized_name_tag
    account = current_account

    {
      name_tag: account.name_tag_active? ? name_tag_json(account) : nil,
      can_set: NameTagsFeature.settable_by?(current_user),
      text_length_limit: Account::NameTag::CUSTOM_TEXT_LENGTH_LIMIT,
    }
  end

  def name_tag_json(account)
    {
      text: account.name_tag_text,
      source: account.name_tag_source,
      local_event_id: account.name_tag_local_event_id&.to_s,
      event_slug: account.name_tag_event_slug,
      expires_at: account.name_tag_expires_at&.iso8601,
    }
  end

  def render_error(key)
    render json: { error: I18n.t("name_tags.errors.#{key}", limit: Account::NameTag::CUSTOM_TEXT_LENGTH_LIMIT) }, status: 422
  end

  def require_name_tags_feature!
    raise ActiveRecord::RecordNotFound unless NameTagsFeature.enabled?
  end

  def require_settable!
    raise ActiveRecord::RecordNotFound unless NameTagsFeature.settable_by?(current_user)
  end
end
