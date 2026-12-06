# frozen_string_literal: true

Fabricator(:local_event) do
  account    { Fabricate.build(:account) }
  title      { sequence(:local_event_title) { |i| "Furmeet #{i}" } }
  starts_at  { 1.week.from_now }
  visibility 'public'
end
