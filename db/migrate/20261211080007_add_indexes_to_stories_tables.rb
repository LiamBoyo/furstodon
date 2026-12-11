# frozen_string_literal: true

# Furstodon: indexes for the story tables, built concurrently so no write is
# ever blocked. Outside a transaction SET LOCAL has no effect, so the lock
# timeout is set for the session and reset at the end.
#
# The partial indexes leave out deleted (and, for discovery, frozen) stories;
# expiry cannot be part of a partial index (now() is not immutable), so the
# queries filter on expires_at themselves.
class AddIndexesToStoriesTables < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  INDEXES = [
    # Followed accounts' stories and an author's own stories, newest first
    [:stories, [:account_id, :id], { name: 'index_stories_on_account_id_and_id_undeleted', order: { id: :desc }, where: 'deleted_at IS NULL' }],
    # Discover: public, live, not frozen, newest first
    [:stories, [:id], { name: 'index_stories_on_id_public_live', order: { id: :desc }, where: 'visibility = 2 AND deleted_at IS NULL AND frozen_at IS NULL' }],
    # Cleanup worker
    [:stories, [:expires_at], { name: 'index_stories_on_expires_at' }],
    [:stories, [:deleted_at], { name: 'index_stories_on_deleted_at', where: 'deleted_at IS NOT NULL' }],
    [:stories, [:retained_until], { name: 'index_stories_on_retained_until', where: 'retained_until IS NOT NULL' }],
    [:stories, [:image_storage_token], { name: 'index_stories_on_image_storage_token', unique: true, where: 'image_storage_token IS NOT NULL' }],

    [:story_views, [:story_id, :account_id], { name: 'index_story_views_on_story_id_and_account_id', unique: true }],
    [:story_views, [:account_id, :story_id], { name: 'index_story_views_on_account_id_and_story_id' }],

    [:story_tags, [:story_id, :account_id], { name: 'index_story_tags_on_story_id_and_account_id', unique: true }],
    [:story_tags, [:account_id], { name: 'index_story_tags_on_account_id' }],

    [:story_audience_entries, [:account_id, :list_type, :target_account_id], { name: 'index_story_audience_entries_on_owner_list_target', unique: true }],
    [:story_audience_entries, [:target_account_id, :list_type, :account_id], { name: 'index_story_audience_entries_on_target_list_owner' }],

    [:story_reports, [:report_id, :story_id], { name: 'index_story_reports_on_report_id_and_story_id', unique: true }],
    [:story_reports, [:story_id], { name: 'index_story_reports_on_story_id' }],
  ].freeze

  def up
    with_lock_timeout do
      INDEXES.each do |table, columns, options|
        add_index table, columns, **options, algorithm: :concurrently, if_not_exists: true
      end
    end
  end

  def down
    with_lock_timeout do
      INDEXES.reverse_each do |table, _columns, options|
        remove_index table, name: options[:name], algorithm: :concurrently, if_exists: true
      end
    end
  end

  private

  def with_lock_timeout
    safety_assured { execute("SET lock_timeout = '5s'") }
    yield
  ensure
    safety_assured { execute('RESET lock_timeout') }
  end
end
