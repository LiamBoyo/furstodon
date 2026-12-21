# frozen_string_literal: true

# Furstodon: an optional expiry on moderation strikes, used only to work out
# the account standing shown to the account owner and to moderators. NULL
# means the strike never expires, which is what every strike issued before
# this migration gets. A nullable column without a default is a metadata-only
# change: no table rewrite, only a brief ACCESS EXCLUSIVE lock. Strikes are
# always read per account (target_account_id is indexed), so there is no
# index on this column.
class AddExpiresAtToAccountWarnings < ActiveRecord::Migration[8.1]
  def up
    # Give up instead of queueing behind a long-running transaction, which
    # would block every other query on `account_warnings` meanwhile.
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    add_column :account_warnings, :expires_at, :datetime
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    remove_column :account_warnings, :expires_at
  end
end
