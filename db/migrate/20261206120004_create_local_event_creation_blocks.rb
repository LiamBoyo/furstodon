# frozen_string_literal: true

# Furstodon: accounts that may not create local events. Only creates a new table.
class CreateLocalEventCreationBlocks < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :local_event_creation_blocks do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :created_by_account, foreign_key: { to_table: :accounts, on_delete: :nullify }
      t.text :reason, null: false, default: ''

      t.timestamps
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :local_event_creation_blocks
  end
end
