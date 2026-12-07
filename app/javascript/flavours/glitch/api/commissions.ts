// Furstodon: the current account's commission status. Local only, so it has
// its own endpoint instead of /api/v1/profile, whose update would federate
// an ActivityPub Update.

import { isAxiosError } from 'axios';

import {
  apiRequestDelete,
  apiRequestGet,
  apiRequestPut,
} from 'flavours/glitch/api';

import type {
  ApiCommissionSettingsJSON,
  ApiCommissionStatus,
} from '../api_types/commissions';

export const apiGetCommission = (signal?: AbortSignal) =>
  apiRequestGet<ApiCommissionSettingsJSON>('v1/commission', undefined, {
    signal,
  });

export const apiUpdateCommission = (params: {
  status: ApiCommissionStatus;
  note: string;
  url: string;
}) => apiRequestPut<ApiCommissionSettingsJSON>('v1/commission', params);

export const apiClearCommission = () =>
  apiRequestDelete<ApiCommissionSettingsJSON>('v1/commission');

/** The server's explanation of a refused change, if any */
export const commissionErrorMessage = (error: unknown) =>
  isAxiosError<{ error?: string } | undefined>(error)
    ? (error.response?.data?.error ?? null)
    : null;
