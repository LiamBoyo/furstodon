// Furstodon: local, non-federated events (/api/v1/local_events)

import type { ApiAccountJSON } from './accounts';

export type LocalEventVisibility = 'public' | 'private';

export type LocalEventParticipationStatus = 'interested' | 'going';

export type LocalEventsScope = 'upcoming' | 'mine' | 'invited';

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

/** /api/v1/local_events/profile_settings */
export interface ApiLocalEventProfileSettingsJSON {
  /** Show upcoming events on the profile and in participant lists */
  show_on_profile: boolean;
}
