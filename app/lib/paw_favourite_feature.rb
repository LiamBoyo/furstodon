# frozen_string_literal: true

# Furstodon: kill switch for the paw favourite icon, read from
# FURSTODON_PAW_FAVOURITE_ENABLED.
#
#   false  (default, also for unset or unknown values): the web UI shows the
#          upstream favourite icon, labels and animation
#   true   the web UI shows a paw print in their place
#
# Purely visual: the favourite API, ActivityPub Like and serializers are the
# same either way.
module PawFavouriteFeature
  module_function

  def enabled?
    ENV.fetch('FURSTODON_PAW_FAVOURITE_ENABLED', 'false').to_s.strip.casecmp?('true')
  end
end
