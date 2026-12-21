// Furstodon: the current account's name tag (/api/v1/name_tag)

export interface ApiOwnNameTagJSON {
  text: string;
  source: 'event' | 'custom';
  local_event_id: string | null;
  event_slug: string | null;
  expires_at: string | null;
}

export interface ApiNameTagSettingsJSON {
  /** The tag while it is shown, null without one or once it expired */
  name_tag: ApiOwnNameTagJSON | null;
  can_set: boolean;
  text_length_limit: number;
}
