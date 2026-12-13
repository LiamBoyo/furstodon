# frozen_string_literal: true

# Furstodon: when set, the account may not post stories (a moderator's
# stories ban; only an admin can lift it). A nullable column without a
# default is a metadata-only change: no table rewrite, only a brief ACCESS
# EXCLUSIVE lock. Nothing looks accounts up by it, so there is no index.
class AddStoriesBannedAtToAccounts < ActiveRecord::Migration[8.1]
  def up
    # Give up instead of queueing behind a long-running transaction, which
    # would block every other query on `accounts` meanwhile.
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    add_column :accounts, :stories_banned_at, :datetime
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    remove_column :accounts, :stories_banned_at
  end
end
