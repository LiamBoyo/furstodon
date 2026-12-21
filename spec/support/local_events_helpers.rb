# frozen_string_literal: true

# Furstodon: run an example with FURSTODON_EVENTS_ENABLED set.
RSpec.shared_context 'with local events enabled' do |mode: 'true'|
  around { |example| ClimateControl.modify(FURSTODON_EVENTS_ENABLED: mode) { example.run } }
end

RSpec.shared_context 'with name tags enabled' do |mode: 'true'|
  around { |example| ClimateControl.modify(FURSTODON_NAME_TAGS_ENABLED: mode) { example.run } }
end

RSpec.shared_context 'with commissions enabled' do |mode: 'true'|
  around { |example| ClimateControl.modify(FURSTODON_COMMISSIONS_ENABLED: mode) { example.run } }
end
