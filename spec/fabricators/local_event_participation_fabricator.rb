# frozen_string_literal: true

Fabricator(:local_event_participation) do
  local_event
  account { Fabricate.build(:account) }
  status  'interested'
end
