# frozen_string_literal: true

# Furstodon: accounts tagged (mentioned) in a story, at most five per story.
# Only creates a new table. Rows go with the story (cascade). No foreign key
# to `accounts`.
class CreateStoryTags < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :story_tags do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.bigint :account_id, null: false

      t.datetime :created_at, null: false
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :story_tags
  end
end
