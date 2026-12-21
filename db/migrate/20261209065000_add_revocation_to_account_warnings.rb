# frozen_string_literal: true

# Furstodon: an admin can revoke a strike for the account standing, with a
# required reason. Revoked strikes are kept, never deleted, and are separate
# from overruled_at, which upstream sets only when an appeal is approved.
# Nullable columns without a default are a metadata-only change: no table
# rewrite, only a brief ACCESS EXCLUSIVE lock. revoked_by_account_id has no
# foreign key (adding one would scan the table under lock); a deleted admin
# account simply leaves a dangling id, shown as a deleted account.
class AddRevocationToAccountWarnings < ActiveRecord::Migration[8.1]
  def up
    # Give up instead of queueing behind a long-running transaction, which
    # would block every other query on `account_warnings` meanwhile.
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    # Strong Migrations cannot inspect a change_table block. It only adds
    # nullable columns without a default, in one ALTER TABLE statement.
    safety_assured do
      change_table :account_warnings, bulk: true do |t|
        t.datetime :revoked_at
        t.bigint :revoked_by_account_id
        t.text :revocation_reason
      end
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    safety_assured do
      change_table :account_warnings, bulk: true do |t|
        t.remove :revoked_at, :revoked_by_account_id, :revocation_reason
      end
    end
  end
end
