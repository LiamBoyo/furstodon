// Furstodon: stories, local to this server

import api, {
  apiRequestDelete,
  apiRequestGet,
  apiRequestPost,
} from 'flavours/glitch/api';

import type { ApiAccountJSON } from '../api_types/accounts';
import type {
  ApiStoryJSON,
  ApiStoryListEntryJSON,
  ApiStoryListJSON,
  ApiStoryListSummaryJSON,
  ApiStoryTrayJSON,
  ApiStoryViewersJSON,
  StoryListType,
  StoryReportCategory,
} from '../api_types/stories';

const storyUrl = (id: string) =>
  `v1/furstodon/stories/${encodeURIComponent(id)}` as const;

const listUrl = (list: StoryListType) =>
  `v1/furstodon/stories/lists/${list}` as const;

export const apiGetStoryTray = () =>
  apiRequestGet<ApiStoryTrayJSON>('v1/furstodon/stories/tray');

export const apiGetStory = (id: string) =>
  apiRequestGet<ApiStoryJSON>(storyUrl(id));

/** The image itself, for servers that do not hand out signed URLs */
export const apiGetStoryMedia = async (mediaPath: string) => {
  const { data } = await api().get<Blob>(mediaPath, { responseType: 'blob' });
  return data;
};

/** Resolves with the story and how many more can be posted today */
export const apiCreateStory = async (
  form: FormData,
  {
    signal,
    onProgress,
  }: { signal?: AbortSignal; onProgress?: (progress: number) => void } = {},
) => {
  const { data, headers } = await api().post<ApiStoryJSON>(
    '/api/v1/furstodon/stories',
    form,
    {
      signal,
      onUploadProgress: ({ progress }) => {
        onProgress?.(progress ?? 0);
      },
    },
  );
  const remaining = Number.parseInt(
    String(headers['x-ratelimit-remaining']),
    10,
  );

  return {
    story: data,
    remaining: Number.isNaN(remaining) ? null : remaining,
  };
};

export const apiDeleteStory = (id: string) => apiRequestDelete(storyUrl(id));

export const apiViewStory = (id: string) =>
  apiRequestPost(`${storyUrl(id)}/view`);

export const apiGetStoryViewers = (id: string) =>
  apiRequestGet<ApiStoryViewersJSON>(`${storyUrl(id)}/viewers`);

export const apiReportStory = (
  id: string,
  report: {
    category: StoryReportCategory;
    comment: string;
    rule_ids?: string[];
  },
) => apiRequestPost(`${storyUrl(id)}/report`, report);

export const apiRemoveOwnStoryTag = (id: string) =>
  apiRequestDelete(`${storyUrl(id)}/tags/me`);

export const apiGetStoryList = (list: StoryListType) =>
  apiRequestGet<ApiStoryListJSON>(`${listUrl(list)}/accounts`);

export const apiAddToStoryList = (list: StoryListType, accountId: string) =>
  apiRequestPost<ApiStoryListEntryJSON>(`${listUrl(list)}/accounts`, {
    account_id: accountId,
  });

export const apiRemoveFromStoryList = (
  list: StoryListType,
  accountId: string,
) =>
  apiRequestDelete(
    `${listUrl(list)}/accounts/${encodeURIComponent(accountId)}`,
  );

/** Followers that are not on the close friends list yet */
export const apiGetCloseFriendCandidates = (q: string, signal?: AbortSignal) =>
  apiRequestGet<ApiAccountJSON[]>(
    `${listUrl('close_friends')}/candidates`,
    { q },
    { signal },
  );

export const apiGetCloseFriendsSummary = () =>
  apiRequestGet<ApiStoryListSummaryJSON>(`${listUrl('close_friends')}/summary`);

/** Accounts of this server only; never looks anything up elsewhere */
export const apiSearchLocalAccounts = async (
  q: string,
  signal?: AbortSignal,
) => {
  const accounts = await apiRequestGet<ApiAccountJSON[]>(
    'v1/accounts/search',
    { q, resolve: false, limit: 20 },
    { signal },
  );
  return accounts.filter(({ acct }) => !acct.includes('@'));
};
