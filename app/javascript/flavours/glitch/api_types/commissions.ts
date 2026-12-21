// Furstodon: the current account's commission status (/api/v1/commission)

export type ApiCommissionStatus = 'open' | 'closed' | 'hidden';

export interface ApiOwnCommissionJSON {
  status: ApiCommissionStatus;
  /** Kept while hidden, so the settings form can restore it */
  note: string | null;
  url: string | null;
}

export interface ApiCommissionSettingsJSON {
  commission: ApiOwnCommissionJSON;
  can_set: boolean;
  note_length_limit: number;
  url_length_limit: number;
}
