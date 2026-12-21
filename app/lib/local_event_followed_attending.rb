# frozen_string_literal: true

# Furstodon: which accounts the viewer follows are going to or interested in
# public local events ("X, Y and 3 more accounts you follow are going").
#
# Left out: private and hidden events, accounts the viewer blocked or muted
# (while the mute lasts), accounts blocking the viewer, suspended accounts and
# accounts that turned off showing their events (show_local_events).
#
# #summaries runs the same few queries for any number of events: one for the
# counts and samples, then the sample accounts with their preloads.
class LocalEventFollowedAttending
  SAMPLE_SIZE = 2
  PARTICIPANTS_LIMIT = 80

  Sample = Struct.new(:account, :status)

  Summary = Struct.new(:going_count, :interested_count, :samples) do
    def total_count
      going_count + interested_count
    end
  end

  # @param viewer [Account, nil]
  def initialize(viewer)
    @viewer = viewer
  end

  # @param events [Array<LocalEvent>]
  # @return [Hash{Integer => Summary}] only events with followed participants
  def summaries(events)
    event_ids = eligible_event_ids(events)
    return {} if @viewer.nil? || event_ids.empty?

    rows = sample_rows(event_ids)
    return {} if rows.empty?

    accounts = Account.includes(:account_stat, user: :role).where(id: rows.pluck('account_id')).index_by(&:id)

    rows.group_by { |row| row['local_event_id'] }.transform_values do |event_rows|
      first = event_rows.first
      samples = event_rows.filter_map do |row|
        account = accounts[row['account_id']]
        Sample.new(account, LocalEventParticipation.statuses.key(row['status'])) if account
      end

      Summary.new(first['going_count'], first['interested_count'], samples)
    end
  end

  # The followed participants of one event, going first, with their accounts
  # @param event [LocalEvent]
  # @return [Array<LocalEventParticipation>]
  def participants(event)
    return [] if @viewer.nil? || eligible_event_ids([event]).empty?

    scope([event.id])
      .includes(account: [:account_stat, { user: :role }])
      .order(status: :desc, created_at: :asc, id: :asc)
      .limit(PARTICIPANTS_LIMIT)
      .to_a
  end

  # Feed ranking as an Arel expression for ORDER BY on local_events: per
  # event, going counts twice and interested once; 0 without followed
  # participants; nil for a signed-out viewer. A correlated subquery, so it
  # uses the (local_event_id, account_id) index. Built from Arel nodes, so no
  # SQL is written as a string.
  def score
    return nil if @viewer.nil?

    participations = LocalEventParticipation.arel_table
    weight = Arel::Nodes::Case.new
      .when(participations[:status].eq(LocalEventParticipation.statuses[:going])).then(2)
      .else(1)

    subquery = scope(nil)
      .where(participations[:local_event_id].eq(LocalEvent.arel_table[:id]))
      .select(Arel::Nodes::Sum.new([weight]))

    Arel::Nodes::NamedFunction.new('COALESCE', [subquery.arel, Arel::Nodes.build_quoted(0)])
  end

  private

  def eligible_event_ids(events)
    events.select { |event| event.public_visibility? && !event.hidden? }.map(&:id)
  end

  # Participations in the given events (all with nil) by accounts the viewer
  # may see here
  def scope(event_ids)
    participations = event_ids.nil? ? LocalEventParticipation.all : LocalEventParticipation.where(local_event_id: event_ids)

    participations
      .joins(:account)
      .merge(Account.without_suspended)
      .where(accounts: { show_local_events: true })
      .where(account_id: Follow.where(account_id: @viewer.id).select(:target_account_id))
      .where.not(account_id: Block.where(account_id: @viewer.id).select(:target_account_id))
      .where.not(account_id: Block.where(target_account_id: @viewer.id).select(:account_id))
      .where.not(account_id: active_mutes.select(:target_account_id))
  end

  def active_mutes
    Mute.where(account_id: @viewer.id).where('mutes.expires_at IS NULL OR mutes.expires_at > ?', Time.now.utc)
  end

  # Per event: the counts and the first SAMPLE_SIZE participations
  def sample_rows(event_ids)
    ranked = scope(event_ids).select(<<~SQL.squish)
      local_event_participations.local_event_id,
      local_event_participations.account_id,
      local_event_participations.status,
      COUNT(*) FILTER (WHERE local_event_participations.status = #{LocalEventParticipation.statuses[:going]}) OVER (PARTITION BY local_event_participations.local_event_id) AS going_count,
      COUNT(*) FILTER (WHERE local_event_participations.status = #{LocalEventParticipation.statuses[:interested]}) OVER (PARTITION BY local_event_participations.local_event_id) AS interested_count,
      ROW_NUMBER() OVER (
        PARTITION BY local_event_participations.local_event_id
        ORDER BY local_event_participations.status DESC, local_event_participations.created_at ASC, local_event_participations.id ASC
      ) AS position
    SQL

    sql = <<~SQL.squish
      SELECT local_event_id, account_id, status, going_count, interested_count
      FROM (#{ranked.to_sql}) ranked
      WHERE position <= #{SAMPLE_SIZE}
      ORDER BY local_event_id, position
    SQL

    LocalEventParticipation.connection.select_all(sql).to_a
  end
end
