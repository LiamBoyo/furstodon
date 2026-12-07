# frozen_string_literal: true

# Furstodon: lets event updates find the accounts showing the event in their
# name tag. Partial, so it only holds the few tagged accounts, and built
# concurrently, so writes to `accounts` are never blocked.
class AddIndexAccountsOnNameTagLocalEventId < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :accounts, :name_tag_local_event_id, where: 'name_tag_local_event_id IS NOT NULL', algorithm: :concurrently
  end
end
