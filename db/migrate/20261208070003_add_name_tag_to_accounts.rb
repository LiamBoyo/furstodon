# frozen_string_literal: true

# Furstodon: a local-only name tag ("🔜 MFF") stored on the account row, so
# serializing an account never needs another query. Nullable columns without
# a default are a metadata-only change: no table rewrite, only a brief ACCESS
# EXCLUSIVE lock. There is deliberately no foreign key to local_events:
# adding and validating one would hold locks on `accounts` for longer; the
# LocalEvent callbacks keep the columns in sync instead.
class AddNameTagToAccounts < ActiveRecord::Migration[8.1]
  def up
    # Give up instead of queueing behind a long-running transaction, which
    # would block every other query on `accounts` meanwhile.
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    # Strong Migrations cannot inspect a change_table block. It only adds
    # nullable columns without a default, in one ALTER TABLE statement.
    safety_assured do
      change_table :accounts, bulk: true do |t|
        t.string :name_tag_text
        t.bigint :name_tag_local_event_id
        # Only set when the tag may link to the event (public events)
        t.string :name_tag_event_slug
        t.datetime :name_tag_expires_at
      end
    end
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    safety_assured do
      change_table :accounts, bulk: true do |t|
        t.remove :name_tag_text, :name_tag_local_event_id, :name_tag_event_slug, :name_tag_expires_at
      end
    end
  end
end
