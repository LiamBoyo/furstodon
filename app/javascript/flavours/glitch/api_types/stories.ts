// Furstodon: stories (/api/v1/furstodon/stories), local to this server

import type { ApiAccountJSON } from './accounts';

export type StoryKind = 'image' | 'text';
export type StoryVisibility = 'followers' | 'close_friends' | 'public';
export type StoryListType = 'close_friends' | 'hidden';
export type StoryReportCategory = 'spam' | 'legal' | 'violation' | 'other';

export interface ApiStoryTagJSON {
  id: string;
  username: string;
  acct: string;
  display_name: string;
}

export interface ApiStoryJSON {
  id: string;
  kind: StoryKind;
  caption: string | null;
  description: string | null;
  overlay_text: string | null;
  overlay_text_color: string | null;
  overlay_position: number | null;
  background_color_from: string | null;
  background_color_to: string | null;
  background_angle: number | null;
  created_at: string;
  expires_at: string;
  own: boolean;
  seen: boolean;
  tagged: boolean;
  tags: ApiStoryTagJSON[];
  account: ApiAccountJSON;

  // Image stories only; image_url is null when the server proxies the media
  image_url?: string | null;
  image_url_expires_in?: number;
  media_path?: string;

  // For the author only
  visibility?: StoryVisibility;
  under_review?: boolean;
  views_count?: number;
}

export interface ApiStoryTrayGroupJSON {
  account: ApiAccountJSON;
  unseen_count: number;
  tagged: boolean;
  stories: { id: string; created_at: string; seen: boolean }[];
}

export interface ApiStoryTrayJSON {
  own: {
    stories: { id: string; created_at: string; under_review: boolean }[];
    can_post: boolean;
    can_post_public: boolean;
    remaining: number;
    resets_at: string;
  };
  following: ApiStoryTrayGroupJSON[];
  discover: ApiStoryTrayGroupJSON[];
}

export interface ApiStoryViewersJSON {
  count: number;
  accounts: ApiAccountJSON[];
}

export interface ApiStoryListEntryJSON {
  account: ApiAccountJSON;
  following: boolean;
}

export interface ApiStoryListJSON {
  limit: number;
  accounts: ApiStoryListEntryJSON[];
}

export interface ApiStoryListSummaryJSON {
  count: number;
  following_count: number;
  limit: number;
}
