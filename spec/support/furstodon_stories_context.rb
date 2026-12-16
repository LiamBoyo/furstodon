# frozen_string_literal: true

# Furstodon: run an example with FURSTODON_STORIES_ENABLED set.
RSpec.shared_context 'with stories enabled' do |mode: 'true'|
  around { |example| ClimateControl.modify(FURSTODON_STORIES_ENABLED: mode) { example.run } }
end
