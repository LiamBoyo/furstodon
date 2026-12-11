# frozen_string_literal: true

# == Schema Information
#
# Table name: stories
#
#  id                    :bigint(8)        not null, primary key
#  background_angle      :integer
#  background_color_from :string
#  background_color_to   :string
#  caption               :string
#  description           :text
#  expires_at            :datetime         not null
#  frozen_at             :datetime
#  image_content_type    :string
#  image_file_name       :string
#  image_file_size       :integer
#  image_storage_token   :string
#  image_updated_at      :datetime
#  kind                  :integer          default("image"), not null
#  legal_hold_until      :datetime
#  overlay_position      :integer
#  overlay_text          :string
#  overlay_text_color    :string
#  retained_until        :datetime
#  reviewed_at           :datetime
#  deleted_at            :datetime
#  visibility            :integer          default("followers"), not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  account_id            :bigint(8)        not null
#

# Furstodon: a local-only story that disappears 24 hours after posting. Never
# federated. Colours are stored only as validated #rrggbb values, never as
# free CSS. Who may see a story is decided by Story.visible_to only.
class Story < ApplicationRecord
  include Story::Visibility

  LIFETIME = 24.hours

  CAPTION_LIMIT = 500
  OVERLAY_TEXT_LIMIT = 120
  DESCRIPTION_LIMIT = 1500
  MAX_TAGS = 5

  HEX_COLOR = /\A#[0-9a-f]{6}\z/
  DEFAULT_OVERLAY_TEXT_COLOR = '#ffffff'

  IMAGE_MIME_TYPES = %w(image/jpeg image/png image/webp).freeze
  IMAGE_LIMIT = (ENV['FURSTODON_STORIES_MAX_IMAGE_SIZE'].presence || 10.megabytes).to_i
  IMAGE_DIMENSIONS = [1080, 1920].freeze
  # Larger images are refused before decoding (decompression bombs)
  IMAGE_MAX_PIXELS = 50_000_000

  enum :kind, { image: 0, text: 1 }, prefix: :kind, validate: true
  enum :visibility, { followers: 0, close_friends: 1, public: 2 }, prefix: :visibility, validate: true

  Paperclip.interpolates(:story_storage_token) { |attachment, _style| attachment.instance.image_storage_token }
  Paperclip.configure { |config| config.register_processor(:furstodon_story_image, Furstodon::StoryImageProcessor) }

  has_attached_file :image,
                    StoriesStorage.paperclip_options.merge(
                      styles: { original: { geometry: "#{IMAGE_DIMENSIONS.join('x')}#", format: 'jpg', file_geometry_parser: FastGeometryParser } },
                      processors: [:furstodon_story_image]
                    )

  belongs_to :account

  has_many :views, class_name: 'StoryView', inverse_of: :story, dependent: :delete_all
  has_many :tags, class_name: 'StoryTag', inverse_of: :story, dependent: :delete_all
  has_many :story_reports, inverse_of: :story, dependent: nil
  has_many :reports, through: :story_reports

  normalizes :overlay_text_color, :background_color_from, :background_color_to, with: ->(value) { value.strip.downcase.presence }
  normalizes :caption, :overlay_text, :description, with: ->(value) { value.strip.presence }

  validates_attachment_content_type :image, content_type: IMAGE_MIME_TYPES
  validates_attachment_size :image, less_than: IMAGE_LIMIT

  validates :caption, length: { maximum: CAPTION_LIMIT }
  validates :overlay_text, length: { maximum: OVERLAY_TEXT_LIMIT }
  validates :description, length: { maximum: DESCRIPTION_LIMIT }
  validates :overlay_text_color, :background_color_from, :background_color_to, format: { with: HEX_COLOR }, allow_nil: true
  validates :overlay_position, numericality: { only_integer: true, in: 0..100 }, allow_nil: true
  validates :background_angle, numericality: { only_integer: true, in: 0..359 }, allow_nil: true
  validates :image, presence: true, if: :kind_image?
  validates :image, absence: true, if: :kind_text?
  validates :background_color_from, presence: true, if: :kind_text?
  validate :validate_text_present, if: :kind_text?
  validate :validate_local_account, on: :create
  validate :validate_public_allowed, on: :create, if: :visibility_public?
  # Never store an image that skipped processing: it would keep its metadata
  validate :validate_image_processed

  before_validation :set_defaults, on: :create
  before_image_post_process :check_image_pixels
  after_image_post_process :set_processed_image_meta

  scope :undeleted, -> { where(deleted_at: nil) }
  scope :unexpired, -> { where(arel_table[:expires_at].gt(Time.now.utc)) }
  # Live for everyone but the author: not deleted, not frozen, not expired
  scope :live, -> { undeleted.unexpired.where(frozen_at: nil) }

  # Metadata is always stripped from story images (see LazyThumbnail)
  def local?
    true
  end

  def expired?
    expires_at <= Time.now.utc
  end

  def frozen_for_review?
    frozen_at.present?
  end

  def live?
    deleted_at.nil? && frozen_at.nil? && !expired?
  end

  # For Admin::ActionLog
  def to_log_human_identifier
    account&.acct
  end

  def retained?
    (retained_until.present? && retained_until > Time.now.utc) ||
      (legal_hold_until.present? && legal_hold_until > Time.now.utc)
  end

  private

  def set_defaults
    self.expires_at ||= Time.now.utc + LIFETIME
    self.overlay_text_color ||= DEFAULT_OVERLAY_TEXT_COLOR if overlay_text.present?
    self.image_storage_token ||= SecureRandom.urlsafe_base64(16) if image.present?
  end

  def validate_text_present
    errors.add(:caption, :blank) if caption.blank? && overlay_text.blank?
  end

  def validate_local_account
    errors.add(:account, :invalid) unless account.nil? || account.local?
  end

  def validate_public_allowed
    errors.add(:visibility, :not_verified) if account.nil? || account.badge_unverified?
  end

  # The processed file is remembered by path, so a later assignment that
  # skipped processing can never inherit an earlier success
  def validate_image_processed
    return unless image.dirty?

    queued = image.queued_for_write[:original]&.path
    return if queued.nil? && image.blank?

    errors.add(:image, @image_rejection || :invalid) unless queued.present? && queued == @image_processed_path
  end

  # Paperclip halts processing when this returns false
  def check_image_pixels
    @image_processed_path = nil
    @image_rejection = nil

    path = image.queued_for_write[:original]&.path
    return true if path.nil?

    geometry = FastGeometryParser.from_file(path)
    return true if geometry.width.to_i * geometry.height.to_i <= IMAGE_MAX_PIXELS

    @image_rejection = :too_large
    false
  rescue Paperclip::Errors::NotIdentifiedByImageMagickError
    @image_rejection = :invalid
    false
  end

  def set_processed_image_meta
    path = image.queued_for_write[:original]&.path
    geometry = path && FastGeometryParser.from_file(path)

    if geometry.present? && [geometry.width.to_i, geometry.height.to_i] == IMAGE_DIMENSIONS
      @image_processed_path = path
    else
      @image_rejection = :invalid
    end

    self.image_content_type = 'image/jpeg'
    self.image_file_name = 'story.jpg'
  rescue Paperclip::Errors::NotIdentifiedByImageMagickError
    @image_rejection = :invalid
  end
end
