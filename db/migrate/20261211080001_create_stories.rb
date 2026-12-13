# frozen_string_literal: true

# Furstodon: local-only stories that expire after 24 hours. Only creates a new
# table. There is deliberately no foreign key to `accounts`: deleted accounts
# are swept by Furstodon::StoriesCleanupWorker, so that reported media can be
# kept for its retention period. Indexes come in a later, concurrent
# migration.
class CreateStories < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :stories do |t|
      t.bigint :account_id, null: false
      # 0 image, 1 text only
      t.integer :kind, limit: 2, null: false, default: 0
      # 0 followers, 1 close friends, 2 public
      t.integer :visibility, limit: 2, null: false, default: 0
      t.string :caption
      t.text :description
      t.string :overlay_text
      t.string :overlay_text_color
      t.integer :overlay_position, limit: 2
      t.string :background_color_from
      t.string :background_color_to
      t.integer :background_angle, limit: 2
      t.string :image_file_name
      t.string :image_content_type
      t.integer :image_file_size
      t.datetime :image_updated_at
      t.string :image_storage_token
      t.datetime :expires_at, null: false
      t.datetime :frozen_at
      t.datetime :reviewed_at
      t.datetime :retained_until
      t.datetime :legal_hold_until
      t.datetime :deleted_at

      t.timestamps
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :stories
  end
end
