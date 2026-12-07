# frozen_string_literal: true

# Furstodon: "interested" / "going" markers on local events. Only creates a new table.
class CreateLocalEventParticipations < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :local_event_participations do |t|
      t.references :local_event, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.integer :status, null: false, default: 0

      t.timestamps
    end

    add_index :local_event_participations, [:local_event_id, :account_id], unique: true, name: 'index_local_event_participations_on_event_and_account'
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :local_event_participations
  end
end
