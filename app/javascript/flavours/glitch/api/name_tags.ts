// Furstodon: the current account's name tag

import { isAxiosError } from 'axios';

import {
  apiRequestDelete,
  apiRequestGet,
  apiRequestPut,
} from 'flavours/glitch/api';

import type { ApiNameTagSettingsJSON } from '../api_types/name_tags';

export const apiGetNameTag = (signal?: AbortSignal) =>
  apiRequestGet<ApiNameTagSettingsJSON>('v1/name_tag', undefined, { signal });

/** Show an event the account marked as "interested" or "going" */
export const apiSetEventNameTag = (localEventId: string) =>
  apiRequestPut<ApiNameTagSettingsJSON>('v1/name_tag', {
    local_event_id: localEventId,
  });

/** A plain-text tag without a link; expiresAt is an ISO date or null */
export const apiSetCustomNameTag = (text: string, expiresAt: string | null) =>
  apiRequestPut<ApiNameTagSettingsJSON>('v1/name_tag', {
    text,
    expires_at: expiresAt,
  });

export const apiClearNameTag = () =>
  apiRequestDelete<ApiNameTagSettingsJSON>('v1/name_tag');

/** The server's explanation of a refused change, if any */
export const nameTagErrorMessage = (error: unknown) =>
  isAxiosError<{ error?: string } | undefined>(error)
    ? (error.response?.data?.error ?? null)
    : null;
