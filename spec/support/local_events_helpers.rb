# frozen_string_literal: true

# Furstodon: run an example with FURSTODON_EVENTS_ENABLED set.
RSpec.shared_context 'with local events enabled' do |mode: 'true'|
  around { |example| ClimateControl.modify(FURSTODON_EVENTS_ENABLED: mode) { example.run } }
end
