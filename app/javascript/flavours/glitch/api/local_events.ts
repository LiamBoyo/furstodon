// Furstodon: local, non-federated events

import {
  apiRequestDelete,
  apiRequestGet,
  apiRequestPatch,
  apiRequestPost,
  apiRequestPut,
} from 'flavours/glitch/api';

import type { ApiAccountJSON } from '../api_types/accounts';
import type {
  ApiLocalEventJSON,
  ApiLocalEventParticipantJSON,
  ApiLocalEventPayload,
  ApiLocalEventProfileSettingsJSON,
  LocalEventParticipationStatus,
  LocalEventsApiScope,
} from '../api_types/local_events';

const eventUrl = (slug: string) =>
  `v1/local_events/${encodeURIComponent(slug)}` as const;

export const apiGetLocalEvents = (
  params: { scope?: LocalEventsApiScope; limit?: number; offset?: number } = {},
  signal?: AbortSignal,
) => apiRequestGet<ApiLocalEventJSON[]>('v1/local_events', params, { signal });

export const apiGetLocalEvent = (slug: string, signal?: AbortSignal) =>
  apiRequestGet<ApiLocalEventJSON>(eventUrl(slug), undefined, { signal });

export const apiCreateLocalEvent = (payload: ApiLocalEventPayload) =>
  apiRequestPost<ApiLocalEventJSON>('v1/local_events', payload);

export const apiUpdateLocalEvent = (
  slug: string,
  payload: ApiLocalEventPayload,
) => apiRequestPut<ApiLocalEventJSON>(eventUrl(slug), payload);

export const apiDeleteLocalEvent = (slug: string) =>
  apiRequestDelete(eventUrl(slug));

export const apiSetLocalEventParticipation = (
  slug: string,
  status: LocalEventParticipationStatus,
) =>
  apiRequestPost<ApiLocalEventJSON>(`${eventUrl(slug)}/participation`, {
    status,
  });

export const apiClearLocalEventParticipation = (slug: string) =>
  apiRequestDelete<ApiLocalEventJSON>(`${eventUrl(slug)}/participation`);

export const apiGetLocalEventParticipants = (
  slug: string,
  signal?: AbortSignal,
) =>
  apiRequestGet<ApiLocalEventParticipantJSON[]>(
    `${eventUrl(slug)}/participants`,
    undefined,
    { signal },
  );

/** Followed accounts going to or interested in a public event, going first */
export const apiGetLocalEventFollowedParticipants = (
  slug: string,
  signal?: AbortSignal,
) =>
  apiRequestGet<ApiLocalEventParticipantJSON[]>(
    `${eventUrl(slug)}/followed_participants`,
    undefined,
    { signal },
  );

export const apiGetLocalEventInvitations = (
  slug: string,
  signal?: AbortSignal,
) =>
  apiRequestGet<ApiAccountJSON[]>(`${eventUrl(slug)}/invitations`, undefined, {
    signal,
  });

export const apiInviteToLocalEvent = (slug: string, accountId: string) =>
  apiRequestPost<ApiAccountJSON>(`${eventUrl(slug)}/invitations`, {
    account_id: accountId,
  });

export const apiRemoveLocalEventInvitation = (
  slug: string,
  accountId: string,
) =>
  apiRequestDelete(
    `${eventUrl(slug)}/invitations/${encodeURIComponent(accountId)}`,
  );

export const apiLookupAccount = (acct: string) =>
  apiRequestGet<ApiAccountJSON>('v1/accounts/lookup', { acct });

/** Upcoming public events the account marked, for its profile */
export const apiGetAccountLocalEvents = (
  accountId: string,
  signal?: AbortSignal,
) =>
  apiRequestGet<ApiLocalEventJSON[]>(
    `v1/accounts/${encodeURIComponent(accountId)}/local_events`,
    undefined,
    { signal },
  );

export const apiGetLocalEventProfileSettings = (signal?: AbortSignal) =>
  apiRequestGet<ApiLocalEventProfileSettingsJSON>(
    'v1/local_events/profile_settings',
    undefined,
    { signal },
  );

export const apiUpdateLocalEventProfileSettings = (
  settings: Partial<ApiLocalEventProfileSettingsJSON>,
) =>
  apiRequestPatch<ApiLocalEventProfileSettingsJSON>(
    'v1/local_events/profile_settings',
    settings,
  );
