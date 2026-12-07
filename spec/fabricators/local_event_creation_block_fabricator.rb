# frozen_string_literal: true

Fabricator(:local_event_creation_block) do
  account { Fabricate.build(:account) }
end
