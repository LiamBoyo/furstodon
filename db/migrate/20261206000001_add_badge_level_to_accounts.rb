# frozen_string_literal: true

class AddBadgeLevelToAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts, :badge_level, :integer, default: 0, null: false
  end
end
