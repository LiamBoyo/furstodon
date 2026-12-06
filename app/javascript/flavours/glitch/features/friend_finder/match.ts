// Egyeztetés: jelölt -> Mastodon fiók, megbízhatósági szinttel.
// A tényleges API-hívást kívülről kapja (opts.search), így itt nincs Mastodon-import.

import type { Candidate } from './parse';

export interface ApiAccountLite {
  id: string;
  acct: string;
  username: string;
  display_name: string;
  note: string;
  url: string;
  avatar: string;
  fields: { name: string; value: string }[];
}

export type Confidence = 'high' | 'medium' | 'low';

export interface Match {
  candidate: Candidate;
  account: ApiAccountLite;
  confidence: Confidence;
}

const RANK: Record<Confidence, number> = { high: 0, medium: 1, low: 2 };

const stripHtml = (html: string) =>
  html
    .replace(/<[^>]*>/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/\s+/g, ' ');

const escapeRe = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

const sleep = (ms: number) =>
  new Promise((resolve) => {
    setTimeout(resolve, ms);
  });

// Szerepel-e a jelölt neve a fiók bio-jában vagy profilmezőiben?
// (pl. "x.com/alice" vagy "@alice" a bio-ban erős jel)
function mentions(account: ApiAccountLite, needle: string): boolean {
  if (needle.length < 3) return false;
  const haystack = [
    account.note,
    ...account.fields.map((f) => f.name),
    ...account.fields.map((f) => f.value),
  ]
    .map(stripHtml)
    .join(' ')
    .toLowerCase();
  const re = new RegExp(
    `(^|[^a-z0-9_.])${escapeRe(needle.toLowerCase())}($|[^a-z0-9_])`,
  );
  return re.test(haystack);
}

export function scoreCandidate(
  c: Candidate,
  a: ApiAccountLite,
  localDomain: string,
): Confidence | null {
  const acct = a.acct.toLowerCase();
  const uname = a.username.toLowerCase();
  const display = a.display_name.trim().toLowerCase();
  const needle = c.username.toLowerCase();

  if (c.kind === 'fediverse') {
    const full = `${needle}@${c.domain}`;
    const isLocal = c.domain === localDomain.toLowerCase();
    return acct === full || (isLocal && acct === needle) ? 'high' : null;
  }

  if (c.kind === 'bluesky') {
    // A Bridgy Fed által áthidalt fiók címformátumát élesben ellenőrizni kell.
    if (acct === `${needle}@bsky.brid.gy`) return 'high';
    return mentions(a, needle) ? 'high' : null;
  }

  // plain (X / Instagram / TikTok / egyéb név)
  if (mentions(a, needle)) return 'high';
  if (uname === needle || display === needle) return 'medium';
  if (
    needle.length >= 4 &&
    (uname.startsWith(needle) || display.includes(needle))
  ) {
    return 'low';
  }
  return null;
}

export function searchQueryFor(c: Candidate): { q: string; resolve: boolean } {
  if (c.kind === 'fediverse') {
    return { q: `${c.username}@${c.domain}`, resolve: true };
  }
  if (c.kind === 'bluesky') {
    return { q: `${c.username}@bsky.brid.gy`, resolve: true };
  }
  return { q: c.username, resolve: false };
}

export interface FindOptions {
  search: (query: string, resolve: boolean) => Promise<ApiAccountLite[]>;
  localDomain: string;
  delayMs?: number;
  signal?: AbortSignal;
  onProgress?: (done: number, total: number) => void;
}

export async function findMatches(
  candidates: Candidate[],
  opts: FindOptions,
): Promise<Match[]> {
  const best = new Map<string, Match>();
  const delay = opts.delayMs ?? 1200; // 300 kérés / 5 perc korlát alatt marad

  for (let i = 0; i < candidates.length; i++) {
    if (opts.signal?.aborted) break;
    const candidate = candidates[i] as Candidate;
    const { q, resolve } = searchQueryFor(candidate);

    try {
      const accounts = await opts.search(q, resolve);
      const scored = accounts
        .map((account) => ({
          candidate,
          account,
          confidence: scoreCandidate(candidate, account, opts.localDomain),
        }))
        .filter((m): m is Match => m.confidence !== null)
        .sort((x, y) => RANK[x.confidence] - RANK[y.confidence])
        .slice(0, 3);

      for (const m of scored) {
        const existing = best.get(m.account.id);
        if (!existing || RANK[m.confidence] < RANK[existing.confidence]) {
          best.set(m.account.id, m);
        }
      }
    } catch {
      // Ez a jelölt kimarad, a többi mehet tovább.
    }

    opts.onProgress?.(i + 1, candidates.length);
    if (i < candidates.length - 1) await sleep(delay);
  }

  return [...best.values()].sort(
    (x, y) => RANK[x.confidence] - RANK[y.confidence],
  );
}
