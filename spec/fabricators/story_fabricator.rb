# frozen_string_literal: true

# Text-only by default, so most specs skip image processing
Fabricator(:story) do
  account { Fabricate.build(:account) }
  kind 'text'
  visibility 'followers'
  caption 'A story'
  background_color_from '#336699'
end

Fabricator(:image_story, from: :story) do
  kind 'image'
  caption nil
  background_color_from nil
  image { attachment_fixture('600x400.jpeg') }
end
