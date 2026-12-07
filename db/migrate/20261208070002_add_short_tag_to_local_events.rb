# frozen_string_literal: true

# Furstodon: an optional short name for a local event (e.g. "MFF"), shown next
# to its title and, later, in name tags. local_events is a small table.
class AddShortTagToLocalEvents < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    add_column :local_events, :short_tag, :string
  end

  def down
    safety_assured { execute("SET LOCAL lock_timeout = '5s'") }

    remove_column :local_events, :short_tag
  end
end
