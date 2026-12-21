# frozen_string_literal: true

# Furstodon: a local-only commission status ("open" / "closed", NULL means
# hidden) with an optional note and link, stored on the account row so
# serializing an account never needs another query. Nullable columns without
# a default are a metadata-only change: no table rewrite, only a brief ACCESS
# EXCLUSIVE lock. Nothing looks accounts up by these columns, so there is no
# index.
class AddCommissionToAccounts < ActiveRecord::Migration[8.1]
  def up
    # Give up instead of queueing behind a long-running transaction, which
    # would block every other query on `accounts` meanwhile.
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    # Strong Migrations cannot inspect a change_table block. It only adds
    # nullable columns without a default, in one ALTER TABLE statement.
    safety_assured do
      change_table :accounts, bulk: true do |t|
        t.integer :commission_status
        t.string :commission_note
        t.string :commission_url
      end
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    safety_assured do
      change_table :accounts, bulk: true do |t|
        t.remove :commission_status, :commission_note, :commission_url
      end
    end
  end
end
