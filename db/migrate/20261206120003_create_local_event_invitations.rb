# frozen_string_literal: true

# Furstodon: who may see a private local event. Only creates a new table.
class CreateLocalEventInvitations < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :local_event_invitations do |t|
      t.references :local_event, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :invited_by_account, foreign_key: { to_table: :accounts, on_delete: :nullify }

      t.timestamps
    end

    add_index :local_event_invitations, [:local_event_id, :account_id], unique: true, name: 'index_local_event_invitations_on_event_and_account'
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :local_event_invitations
  end
end
