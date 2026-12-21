# frozen_string_literal: true

# Furstodon: links a moderation report to the story it is about, like
# collection_reports does for collections. Only creates a new table. The
# foreign key to `stories` deliberately does NOT cascade: a reported story
# must not vanish under its report. Furstodon::StoryPurgeService deletes
# these rows first, in the same transaction as the story.
class CreateStoryReports < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :story_reports do |t|
      t.references :report, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :story, null: false, foreign_key: true, index: false

      t.datetime :created_at, null: false
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :story_reports
  end
end
