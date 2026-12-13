# frozen_string_literal: true

# Story only accepts an image that really went through
# Furstodon::StoryImageProcessor, and rails_helper stubs processing out
# unless an example carries :attachment_processing. The generic fabricator
# check in spec/fabrication/fabricators_spec.rb has no such tag, so give it
# real processing for the image story factory instead of loosening the model.
RSpec.configure do |config|
  config.define_derived_metadata(file_path: %r{/spec/fabrication/fabricators_spec\.rb\z}) do |metadata|
    metadata[:attachment_processing] = metadata[:furstodon_story_files] = true if metadata[:full_description].to_s.start_with?('The image_story factory')
  end

  # Real processing writes real files; do not leave them for later examples
  config.after(:example, :furstodon_story_files) do
    FileUtils.rm_rf(StoriesStorage.filesystem_root)
  end
end
