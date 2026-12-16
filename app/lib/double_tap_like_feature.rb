# frozen_string_literal: true

# Furstodon: kill switch for liking posts with a double tap on their media,
# read from FURSTODON_DOUBLE_TAP_LIKE_ENABLED.
#
#   false  (default, also for unset or unknown values): a double tap zooms the
#          image or makes the video full screen, as upstream
#   true   a double tap on an image, GIF or video likes the post
#
# Web UI only: it sends the same favourite request as the like button.
module DoubleTapLikeFeature
  module_function

  def enabled?
    ENV.fetch('FURSTODON_DOUBLE_TAP_LIKE_ENABLED', 'false').to_s.strip.casecmp?('true')
  end
end
