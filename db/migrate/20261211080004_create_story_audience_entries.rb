# frozen_string_literal: true

# Furstodon: an account's private story lists, "close friends" (list_type 0)
# and "hidden" (list_type 1), at most 150 entries each. Only the owner sees
# them; the listed account is never told. Only creates a new table. No
# foreign keys to `accounts`.
class CreateStoryAudienceEntries < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :story_audience_entries do |t|
      t.bigint :account_id, null: false
      t.bigint :target_account_id, null: false
      t.integer :list_type, limit: 2, null: false

      t.datetime :created_at, null: false
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :story_audience_entries
  end
end
