# frozen_string_literal: true

# Furstodon: kill switch for editing a local account's display name and bio
# from the admin panel, read from FURSTODON_ADMIN_PROFILE_EDIT_ENABLED.
#
#   false  (default, also for unset or unknown values): form hidden, route 404
#   true   moderators allowed by AccountPolicy#update_profile? can use it
module AdminProfileEditFeature
  module_function

  def enabled?
    ENV.fetch('FURSTODON_ADMIN_PROFILE_EDIT_ENABLED', 'false').to_s.strip.casecmp?('true')
  end
end
