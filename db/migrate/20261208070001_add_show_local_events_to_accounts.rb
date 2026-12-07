# frozen_string_literal: true

# Furstodon: whether an account shows its upcoming events on its profile and
# in event participant lists. A non-volatile default makes this a metadata-only
# change on PostgreSQL 11+: no table rewrite, only a brief ACCESS EXCLUSIVE lock.
class AddShowLocalEventsToAccounts < ActiveRecord::Migration[8.1]
  def up
    # Give up instead of queueing behind a long-running transaction, which
    # would block every other query on `accounts` meanwhile.
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    add_column :accounts, :show_local_events, :boolean, default: true, null: false
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    remove_column :accounts, :show_local_events
  end
end
