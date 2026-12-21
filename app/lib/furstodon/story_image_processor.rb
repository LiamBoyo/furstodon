# frozen_string_literal: true

# Furstodon: the Paperclip processor for story images. Same cropping and
# resizing as the libvips LazyThumbnail, but the saved JPEG carries no
# metadata at all: libvips would otherwise write a small EXIF block of its
# own, and the ICC profile is kept by the upstream processor. Colours are
# converted to sRGB first, so dropping the profile does not shift them.
module Furstodon
  class StoryImageProcessor < Paperclip::LazyThumbnail
    JPEG_QUALITY = 85

    private

    def transformed_image
      image = super
      return image unless image.get_typeof('icc-profile-data').positive?

      image.icc_transform('srgb', embedded: true)
    rescue Vips::Error
      image
    end

    def save_options
      { Q: JPEG_QUALITY, interlace: true, strip: true }
    end
  end
end
