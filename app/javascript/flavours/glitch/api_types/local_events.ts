// Furstodon: local, non-federated events (/api/v1/local_events)

import type { ApiAccountJSON } from './accounts';

export type LocalEventVisibility = 'public' | 'private';

export type LocalEventParticipationStatus = 'interested' | 'going';

export type LocalEventsScope = 'upcoming' | 'mine' | 'invited';

/**
 * Scopes of /api/v1/local_events; feed: up to 6 events for the home feed
 * block, those with followed participants first
 */
export type LocalEventsApiScope = LocalEventsScope | 'feed';

export interface ApiLocalEventJSON {
  id: string;
  slug: string;
  title: string;
  /** Short name, e.g. "MFF"; shown next to the title and in name tags */
  short_tag: string | null;
  description: string;
  starts_at: string;
  ends_at: string | null;
  location: string;
  url: string | null;
  visibility: LocalEventVisibility;
  hidden: boolean;
  ended: boolean;
  interested_count: number;
  going_count: number;
  /** interested + going */
  participants_count: number;
  /** The current user's mark, null when none or logged out */
  participation: LocalEventParticipationStatus | null;
  /**
   * The mark of the account whose profile lists the event; only in
   * /api/v1/accounts/:id/local_events
   */
  profile_participation?: LocalEventParticipationStatus | null;
  /**
   * Name tags (only while they are enabled): the text a tag taken from this
   * event shows, null when it cannot give one (a private event without a
   * short tag)
   */
  name_tag_text?: string | null;
  /** Whether the current account shows this event in its name tag */
  in_my_name_tag?: boolean;
  /**
   * Accounts the current user follows that are going or interested (public
   * events only, signed in); null when none, missing when not computed
   */
  followed_attending?: ApiLocalEventFollowedAttendingJSON | null;
  created_at: string;
  updated_at: string;
  account: ApiAccountJSON;
}

export interface ApiLocalEventPayload {
  title: string;
  short_tag: string | null;
  description: string;
  starts_at: string;
  ends_at: string | null;
  location: string;
  url: string | null;
  visibility: LocalEventVisibility;
}

export interface ApiLocalEventParticipantJSON {
  status: LocalEventParticipationStatus;
  account: ApiAccountJSON;
}

/** Followed accounts going to or interested in an event: counts, 2 samples */
export interface ApiLocalEventFollowedAttendingJSON {
  going_count: number;
  interested_count: number;
  /** Up to two, going first */
  accounts: ApiLocalEventParticipantJSON[];
}

/** /api/v1/local_events/profile_settings */
export interface ApiLocalEventProfileSettingsJSON {
  /** Show upcoming events on the profile and in participant lists */
  show_on_profile: boolean;
}
