import type { ApiCustomEmojiJSON } from './custom_emoji';

export interface ApiAccountFieldJSON {
  name: string;
  value: string;
  verified_at: string | null;
}

export interface ApiAccountRoleJSON {
  color: string;
  id: string;
  name: string;
}

type ApiFeaturePolicy =
  | 'public'
  | 'followers'
  | 'following'
  | 'disabled'
  | 'unsupported_policy';

type ApiUserFeaturePolicy =
  | 'automatic'
  | 'manual'
  | 'denied'
  | 'missing'
  | 'unknown';

interface ApiFeaturePolicyJSON {
  automatic: ApiFeaturePolicy[];
  manual: ApiFeaturePolicy[];
  current_user: ApiUserFeaturePolicy;
}

// See app/serializers/rest/account_serializer.rb
// Furstodon: verification badge levels, mirrors `Account.badge_levels`
export type ApiBadgeLevel = 'unverified' | 'user' | 'organization';

// Furstodon: local name tag after the display name ("🔜 MFF"), see
// REST::AccountSerializer#name_tag. Only present while the tag is shown.
export interface ApiNameTagJSON {
  text: string;
  /** Set when the tag links to a public event */
  event_slug: string | null;
}

// Furstodon: local commission status on the profile, see
// REST::AccountSerializer#commission. Absent while hidden.
export interface ApiCommissionJSON {
  status: 'open' | 'closed';
  note: string | null;
  /** Only ever an http(s) link */
  url: string | null;
}

export interface BaseApiAccountJSON {
  acct: string;
  avatar: string;
  avatar_static: string;
  avatar_description: string;
  bot: boolean;
  created_at: string;
  discoverable?: boolean;
  indexable: boolean;
  display_name: string;
  emojis: ApiCustomEmojiJSON[];
  feature_approval: ApiFeaturePolicyJSON;
  fields: ApiAccountFieldJSON[];
  followers_count: number;
  following_count: number;
  group: boolean;
  header: string;
  header_static: string;
  header_description: string;
  id: string;
  last_status_at: string | null;
  locked: boolean;
  show_media: boolean;
  show_media_replies: boolean;
  show_featured: boolean;
  noindex?: boolean;
  note: string;
  roles?: ApiAccountRoleJSON[];
  statuses_count: number;
  uri: string;
  url?: string;
  username: string;
  moved?: ApiAccountJSON;
  suspended?: boolean;
  limited?: boolean;
  memorial?: boolean;
  hide_collections: boolean;
  email_subscriptions?: boolean;
  invalid_handle?: boolean;
  // Furstodon: local verification badge (see REST::AccountSerializer)
  badge_level?: ApiBadgeLevel;
  // Furstodon: local name tag
  name_tag?: ApiNameTagJSON | null;
  // Furstodon: local commission status
  commission?: ApiCommissionJSON | null;
}

// See app/serializers/rest/muted_account_serializer.rb
export interface ApiMutedAccountJSON extends BaseApiAccountJSON {
  mute_expires_at?: string | null;
}

// For now, we have the same type representing both `Account` and `MutedAccount`
// objects, but we should refactor this in the future.
export type ApiAccountJSON = ApiMutedAccountJSON;

// See app/serializers/rest/familiar_followers_serializer.rb
export type ApiFamiliarFollowersJSON = {
  id: string;
  accounts: ApiAccountJSON[];
}[];
