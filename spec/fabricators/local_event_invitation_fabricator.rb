# frozen_string_literal: true

Fabricator(:local_event_invitation) do
  local_event
  account { Fabricate.build(:account) }
end
