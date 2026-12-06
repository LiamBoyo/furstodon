// Furstodon: "Find your friends" page.
// Uses only the existing Mastodon API (`v2/search`, `v1/accounts/relationships`,
// `v1/accounts/:id/follow`); the pasted list never leaves the browser.

import { useCallback, useRef, useState } from 'react';

import { defineMessages, useIntl } from 'react-intl';

import { Helmet } from '@unhead/react/helmet';
import { isAxiosError } from 'axios';

import PeopleIcon from '@/material-icons/400-24px/group.svg?react';
import { followAccountSuccess } from 'flavours/glitch/actions/accounts_typed';
import { apiRequestGet } from 'flavours/glitch/api';
import { apiFollowAccount } from 'flavours/glitch/api/accounts';
import type { ApiRelationshipJSON } from 'flavours/glitch/api_types/relationships';
import { Column } from 'flavours/glitch/components/column';
import { ColumnHeader } from 'flavours/glitch/components/column_header';
import { NotSignedInIndicator } from 'flavours/glitch/components/not_signed_in_indicator';
import { useIdentity } from 'flavours/glitch/identity_context';
import { domain as localDomain } from 'flavours/glitch/initial_state';
import { useAppDispatch } from 'flavours/glitch/store';

import { findMatches } from './match';
import type { ApiAccountLite, Match } from './match';
import { parseInput } from './parse';
import type { SourceType } from './parse';

const messages = defineMessages({
  title: { id: 'friend_finder.title', defaultMessage: 'Find your friends' },
  intro: {
    id: 'friend_finder.intro',
    defaultMessage:
      'Paste a list of usernames or upload an export file. The processing happens in your browser; we only search our own server for matching accounts.',
  },
  source: {
    id: 'friend_finder.source',
    defaultMessage: 'Where is the list from?',
  },
  paste: {
    id: 'friend_finder.paste',
    defaultMessage: 'Usernames, one per line',
  },
  file: { id: 'friend_finder.file', defaultMessage: 'Or upload a file' },
  fileTooLarge: {
    id: 'friend_finder.file_too_large',
    defaultMessage: 'This file is too large (max. 5 MB).',
  },
  search: { id: 'friend_finder.search', defaultMessage: 'Search' },
  cancel: { id: 'friend_finder.cancel', defaultMessage: 'Cancel' },
  follow: { id: 'friend_finder.follow', defaultMessage: 'Follow selected' },
  noResults: {
    id: 'friend_finder.no_results',
    defaultMessage: 'No matching accounts found.',
  },
  xArchive: {
    id: 'friend_finder.x_archive',
    defaultMessage:
      'This X archive file only contains numeric IDs, not usernames. Please paste the usernames instead.',
  },
  truncated: {
    id: 'friend_finder.truncated',
    defaultMessage: 'Only the first 1000 entries were used.',
  },
  rateLimited: {
    id: 'friend_finder.rate_limited',
    defaultMessage:
      'You have reached the server’s rate limit. Please try again later.',
  },
  error: {
    id: 'friend_finder.error',
    defaultMessage: 'Something went wrong. Please try again.',
  },
  high: { id: 'friend_finder.high', defaultMessage: 'Likely' },
  medium: { id: 'friend_finder.medium', defaultMessage: 'Possible' },
  low: { id: 'friend_finder.low', defaultMessage: 'Unsure' },
  done: {
    id: 'friend_finder.done',
    defaultMessage:
      'Followed {count, plural, one {# account} other {# accounts}}.',
  },
});

const MAX_FILE_SIZE = 5 * 1024 * 1024;
// Longer waits are not worth it (e.g. the follow limit resets after 24 hours).
const MAX_RATE_LIMIT_WAIT_MS = 5 * 60 * 1000;

const sleep = (ms: number) =>
  new Promise((resolve) => {
    setTimeout(resolve, ms);
  });

class RateLimitedError extends Error {}

// Mastodon answers 429 without `Retry-After`; it sends `X-RateLimit-Reset`
// (an ISO 8601 timestamp) instead, both from Rack::Attack and RateLimiter.
function rateLimitWaitMs(error: unknown): number | null {
  if (!isAxiosError(error) || error.response?.status !== 429) return null;

  const reset = Date.parse(
    String(error.response.headers['x-ratelimit-reset'] ?? ''),
  );

  return Number.isNaN(reset) ? 60_000 : Math.max(reset - Date.now(), 1000);
}

// On 429, wait until the limit resets and retry (max. 3 times). If that would
// take too long, give up with RateLimitedError.
async function withRateLimit<T>(
  fn: () => Promise<T>,
  signal?: AbortSignal,
): Promise<T> {
  for (let attempt = 0; ; attempt++) {
    try {
      return await fn();
    } catch (e) {
      const wait = rateLimitWaitMs(e);

      if (wait === null) throw e;
      if (attempt >= 3 || wait > MAX_RATE_LIMIT_WAIT_MS) {
        throw new RateLimitedError();
      }

      await sleep(wait);
      if (signal?.aborted) throw e;
    }
  }
}

const makeSearch = (signal: AbortSignal) => (q: string, resolve: boolean) =>
  withRateLimit(async () => {
    const res = await apiRequestGet<{ accounts: ApiAccountLite[] }>(
      'v2/search',
      { q, type: 'accounts', resolve, limit: 5 },
      { signal },
    );
    return res.accounts;
  }, signal);

// Drop accounts the user already follows, requested, blocks or mutes.
async function dropKnown(matches: Match[]): Promise<Match[]> {
  const skip = new Set<string>();
  const ids = matches.map((m) => m.account.id);

  for (let i = 0; i < ids.length; i += 40) {
    const chunk = ids.slice(i, i + 40);
    const rels = await withRateLimit(() =>
      apiRequestGet<ApiRelationshipJSON[]>('v1/accounts/relationships', {
        id: chunk,
      }),
    );
    rels.forEach((r) => {
      if (r.following || r.requested || r.blocking || r.muting) skip.add(r.id);
    });
  }

  return matches.filter((m) => !skip.has(m.account.id));
}

const SOURCES: { value: SourceType; label: string }[] = [
  { value: 'x', label: 'X / Twitter' },
  { value: 'instagram', label: 'Instagram' },
  { value: 'tiktok', label: 'TikTok' },
  { value: 'bluesky', label: 'Bluesky' },
  { value: 'other', label: 'Facebook / other' },
];

export const FriendFinder: React.FC<{ multiColumn?: boolean }> = ({
  multiColumn,
}) => {
  const intl = useIntl();
  const dispatch = useAppDispatch();
  const { signedIn } = useIdentity();
  const [text, setText] = useState('');
  const [source, setSource] = useState<SourceType>('x');
  const [busy, setBusy] = useState(false);
  const [progress, setProgress] = useState<[number, number]>([0, 0]);
  const [matches, setMatches] = useState<Match[] | null>(null);
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [note, setNote] = useState<string | null>(null);
  const abortRef = useRef<AbortController | null>(null);

  const errorMessage = useCallback(
    (e: unknown) =>
      intl.formatMessage(
        e instanceof RateLimitedError ? messages.rateLimited : messages.error,
      ),
    [intl],
  );

  const handleTextChange = useCallback(
    (e: React.ChangeEvent<HTMLTextAreaElement>) => {
      setText(e.target.value);
    },
    [],
  );

  const handleSourceChange = useCallback(
    (e: React.ChangeEvent<HTMLSelectElement>) => {
      setSource(e.target.value as SourceType);
    },
    [],
  );

  const handleFileChange = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      const file = e.target.files?.[0];
      if (!file) return;

      if (file.size > MAX_FILE_SIZE) {
        setNote(intl.formatMessage(messages.fileTooLarge));
        return;
      }

      void file.text().then((content) => {
        setText(content);
        setNote(null);
      });
    },
    [intl],
  );

  const handleCancel = useCallback(() => {
    abortRef.current?.abort();
  }, []);

  const handleSearch = useCallback(async () => {
    const parsed = parseInput(text, source);
    setNote(null);
    setMatches(null);

    if (parsed.warning === 'x_archive_ids_only') {
      setNote(intl.formatMessage(messages.xArchive));
      return;
    }
    if (parsed.truncated) setNote(intl.formatMessage(messages.truncated));

    const controller = new AbortController();
    abortRef.current = controller;
    setBusy(true);
    setProgress([0, parsed.candidates.length]);

    try {
      const found = await findMatches(parsed.candidates, {
        search: makeSearch(controller.signal),
        localDomain: localDomain ?? window.location.hostname,
        signal: controller.signal,
        onProgress: (done, total) => {
          setProgress([done, total]);
        },
      });
      const fresh = await dropKnown(found);
      setMatches(fresh);
      setSelected(
        new Set(
          fresh.filter((m) => m.confidence === 'high').map((m) => m.account.id),
        ),
      );
    } catch (e) {
      setNote(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }, [text, source, intl, errorMessage]);

  const handleFollow = useCallback(async () => {
    const controller = new AbortController();
    abortRef.current = controller;
    setBusy(true);
    let count = 0;
    let failure: string | null = null;

    try {
      for (const id of selected) {
        if (controller.signal.aborted) break;
        const relationship = await withRateLimit(
          () => apiFollowAccount(id),
          controller.signal,
        );
        // Keep the rest of the UI (profiles, counters) in sync.
        dispatch(
          followAccountSuccess({ relationship, alreadyFollowing: false }),
        );
        count += 1;
        await sleep(600);
      }
    } catch (e) {
      failure = errorMessage(e);
    } finally {
      setBusy(false);
      setMatches(null);
      setSelected(new Set());
      setNote(
        [intl.formatMessage(messages.done, { count }), failure]
          .filter(Boolean)
          .join(' '),
      );
    }
  }, [selected, intl, dispatch, errorMessage]);

  const handleSearchClick = useCallback(() => {
    void handleSearch();
  }, [handleSearch]);

  const handleFollowClick = useCallback(() => {
    void handleFollow();
  }, [handleFollow]);

  const handleToggle = useCallback((e: React.ChangeEvent<HTMLInputElement>) => {
    const id = e.target.value;
    setSelected((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }, []);

  return (
    <Column
      bindToDocument={!multiColumn}
      label={intl.formatMessage(messages.title)}
    >
      <ColumnHeader
        title={intl.formatMessage(messages.title)}
        icon='users'
        iconComponent={PeopleIcon}
        multiColumn={multiColumn}
      />

      <div className='scrollable'>
        {signedIn ? (
          <div className='friend-finder'>
            <p>{intl.formatMessage(messages.intro)}</p>

            <label>
              {intl.formatMessage(messages.source)}{' '}
              <select
                value={source}
                onChange={handleSourceChange}
                disabled={busy}
              >
                {SOURCES.map((s) => (
                  <option key={s.value} value={s.value}>
                    {s.label}
                  </option>
                ))}
              </select>
            </label>

            <textarea
              value={text}
              onChange={handleTextChange}
              placeholder={intl.formatMessage(messages.paste)}
              aria-label={intl.formatMessage(messages.paste)}
              rows={8}
              disabled={busy}
            />

            <label>
              {intl.formatMessage(messages.file)}{' '}
              <input
                type='file'
                accept='.txt,.csv,.json,.js'
                onChange={handleFileChange}
                disabled={busy}
              />
            </label>

            <div className='friend-finder__actions'>
              {busy ? (
                <button
                  type='button'
                  className='button button-secondary'
                  onClick={handleCancel}
                >
                  {intl.formatMessage(messages.cancel)}
                </button>
              ) : (
                <button
                  type='button'
                  className='button'
                  onClick={handleSearchClick}
                  disabled={!text.trim()}
                >
                  {intl.formatMessage(messages.search)}
                </button>
              )}
              {busy && progress[1] > 0 && (
                <progress value={progress[0]} max={progress[1]} />
              )}
            </div>

            {note && <p role='status'>{note}</p>}

            {matches?.length === 0 && (
              <p>{intl.formatMessage(messages.noResults)}</p>
            )}

            {matches && matches.length > 0 && (
              <>
                <ul className='friend-finder__list'>
                  {matches.map((m) => (
                    <li key={m.account.id}>
                      <label>
                        <input
                          type='checkbox'
                          value={m.account.id}
                          checked={selected.has(m.account.id)}
                          onChange={handleToggle}
                          disabled={busy}
                        />
                        <img
                          src={m.account.avatar}
                          alt=''
                          width={32}
                          height={32}
                        />
                        <span className='friend-finder__name'>
                          {m.account.display_name || m.account.username}
                          <small> @{m.account.acct}</small>
                        </span>
                        <span
                          className={`friend-finder__badge friend-finder__badge--${m.confidence}`}
                        >
                          {intl.formatMessage(messages[m.confidence])}
                        </span>
                      </label>
                    </li>
                  ))}
                </ul>
                <button
                  type='button'
                  className='button'
                  onClick={handleFollowClick}
                  disabled={busy || selected.size === 0}
                >
                  {intl.formatMessage(messages.follow)} ({selected.size})
                </button>
              </>
            )}
          </div>
        ) : (
          <NotSignedInIndicator />
        )}
      </div>

      <Helmet>
        <title>{intl.formatMessage(messages.title)}</title>
        <meta name='robots' content='noindex' />
      </Helmet>
    </Column>
  );
};

// eslint-disable-next-line import/no-default-export
export default FriendFinder;
