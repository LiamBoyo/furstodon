# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Story do
  describe 'defaults' do
    it 'expires 24 hours after posting' do
      freeze_time do
        story = Fabricate(:story)

        expect(story.expires_at).to eq 24.hours.from_now
      end
    end

    it 'gives overlay text a white colour unless one is chosen' do
      expect(Fabricate(:story, overlay_text: 'Hi').overlay_text_color).to eq '#ffffff'
      expect(Fabricate(:story, overlay_text: 'Hi', overlay_text_color: '#FF00AA').overlay_text_color).to eq '#ff00aa'
      expect(Fabricate(:story).overlay_text_color).to be_nil
    end
  end

  describe 'validations' do
    it 'accepts only #rrggbb colours' do
      ['red', '#fff', '#12345g', 'url(javascript:x)', '#123456; color: red', 'rgb(1,2,3)'].each do |value|
        story = Fabricate.build(:story, background_color_from: value)
        expect(story).to_not be_valid, value
        expect(story.errors[:background_color_from]).to be_present
      end

      %w(overlay_text_color background_color_to).each do |attribute|
        expect(Fabricate.build(:story, attribute => 'blue')).to_not be_valid
        expect(Fabricate.build(:story, attribute => ' #A1B2C3 ')).to be_valid
      end
    end

    it 'limits text lengths' do
      expect(Fabricate.build(:story, caption: 'a' * 500)).to be_valid
      expect(Fabricate.build(:story, caption: 'a' * 501)).to_not be_valid
      expect(Fabricate.build(:story, overlay_text: 'a' * 121)).to_not be_valid
      expect(Fabricate.build(:story, description: 'a' * 1501)).to_not be_valid
    end

    it 'keeps the overlay position and gradient angle in range' do
      expect(Fabricate.build(:story, overlay_position: 0)).to be_valid
      expect(Fabricate.build(:story, overlay_position: 100)).to be_valid
      expect(Fabricate.build(:story, overlay_position: 101)).to_not be_valid
      expect(Fabricate.build(:story, overlay_position: -1)).to_not be_valid
      expect(Fabricate.build(:story, background_angle: 359)).to be_valid
      expect(Fabricate.build(:story, background_angle: 360)).to_not be_valid
    end

    it 'needs a background and some text for a text-only story' do
      expect(Fabricate.build(:story, background_color_from: nil)).to_not be_valid
      expect(Fabricate.build(:story, caption: nil)).to_not be_valid
      expect(Fabricate.build(:story, caption: nil, overlay_text: 'Hello')).to be_valid
    end

    it 'needs an image for an image story and none for a text story' do
      expect(Fabricate.build(:story, kind: 'image', background_color_from: nil)).to_not be_valid
      expect(Fabricate.build(:story, image: attachment_fixture('600x400.jpeg'))).to_not be_valid
    end

    it 'belongs to local accounts only' do
      expect(Fabricate.build(:story, account: Fabricate(:account, domain: 'remote.example'))).to_not be_valid
    end

    it 'rejects unknown kinds and visibilities' do
      expect(Fabricate.build(:story, kind: 'video')).to_not be_valid
      expect(Fabricate.build(:story, visibility: 'direct')).to_not be_valid
    end

    it 'allows public stories only for verified accounts' do
      expect(Fabricate.build(:story, visibility: 'public', account: Fabricate(:account))).to_not be_valid
      expect(Fabricate.build(:story, visibility: 'public', account: Fabricate(:account, badge_level: 'user'))).to be_valid
      expect(Fabricate.build(:story, visibility: 'public', account: Fabricate(:account, badge_level: 'organization'))).to be_valid
    end
  end

  describe 'image processing', :attachment_processing do
    it 'never stores an image that skipped processing' do
      story = Fabricate.build(:image_story)
      story.image.post_processing = false
      story.image = attachment_fixture('story_exif_gps.jpg')

      expect(story).to_not be_valid
      expect(story.errors[:image]).to be_present
    end

    it 'stores a 1080x1920 JPEG without EXIF or GPS data, outside public/' do
      story = Fabricate(:image_story, image: attachment_fixture('story_exif_gps.jpg'))
      path = story.image.path

      expect(path).to_not start_with Rails.public_path.to_s
      expect(path).to end_with "stories/#{story.image_storage_token}.jpg"
      expect(story.image_storage_token.length).to eq 22
      expect(story.image_content_type).to eq 'image/jpeg'

      image = Vips::Image.new_from_file(path)
      expect([image.width, image.height]).to eq [1080, 1920]
      expect(image.get_fields).to_not include('exif-data')
      expect(image.get_fields.grep(/exif|gps|xmp|iptc/i)).to be_empty
      expect(File.binread(path)).to_not include('FurstodonTestCam')
    end

    it 'crops landscape images to 9:16 too' do
      story = Fabricate(:image_story)
      image = Vips::Image.new_from_file(story.image.path)

      expect([image.width, image.height]).to eq [1080, 1920]
    end

    it 'accepts PNG and WebP' do
      expect(Fabricate.build(:image_story, image: attachment_fixture('600x400.png'))).to be_valid
      expect(Fabricate.build(:image_story, image: attachment_fixture('600x400.webp'))).to be_valid
    end

    it 'rejects GIF, HEIC and disguised files' do
      expect(Fabricate.build(:image_story, image: attachment_fixture('attachment.gif'))).to_not be_valid
      expect(Fabricate.build(:image_story, image: attachment_fixture('600x400.heic'))).to_not be_valid

      disguised = Rack::Test::UploadedFile.new(file_fixture('attachment.gif'), 'image/jpeg', original_filename: 'photo.jpg')
      expect(Fabricate.build(:image_story, image: disguised)).to_not be_valid
    end

    it 'refuses images with too many pixels and never stores them' do
      stub_const('Story::IMAGE_MAX_PIXELS', 1_000)
      story = Fabricate.build(:image_story, image: attachment_fixture('story_exif_gps.jpg'))

      expect(story.save).to be false
      expect(story.errors[:image]).to be_present
      expect(Dir.glob(File.join(StoriesStorage.filesystem_root, 'stories', '*'))).to_not include(a_string_including(story.image_storage_token.to_s.presence || 'none'))
    end
  end

  describe '.live' do
    it 'leaves out deleted, frozen and expired stories' do
      live = Fabricate(:story)
      Fabricate(:story, deleted_at: Time.now.utc)
      Fabricate(:story, frozen_at: Time.now.utc)
      expired = Fabricate(:story)
      expired.update!(expires_at: 1.minute.ago)

      expect(described_class.live).to contain_exactly(live)
    end
  end
end
