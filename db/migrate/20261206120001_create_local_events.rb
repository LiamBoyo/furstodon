# frozen_string_literal: true

# Furstodon: local, non-federated events. Only creates a new table.
class CreateLocalEvents < ActiveRecord::Migration[8.1]
  def up
    # Creating the foreign key briefly locks `accounts`: give up instead of
    # queueing behind a long-running transaction.
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    create_table :local_events do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.string :slug, null: false
      t.string :title, null: false
      t.text :description, null: false, default: ''
      t.datetime :starts_at, null: false
      t.datetime :ends_at
      t.string :location, null: false, default: ''
      t.string :url
      t.integer :visibility, null: false, default: 0
      t.datetime :hidden_at

      t.timestamps
    end

    add_index :local_events, :slug, unique: true
    add_index :local_events, :starts_at, where: '(visibility = 0) AND (hidden_at IS NULL)', name: 'index_local_events_on_starts_at_public'
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    drop_table :local_events
  end
end
