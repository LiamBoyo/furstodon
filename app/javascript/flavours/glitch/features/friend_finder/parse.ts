// Bemenet feldolgozása: beillesztett szöveg vagy feltöltött fájl -> jelöltek listája.
// Tiszta modul, nem importál semmit a Mastodonból, így külön tesztelhető.

export type SourceType = 'x' | 'instagram' | 'tiktok' | 'bluesky' | 'other';

export interface Candidate {
  raw: string;
  kind: 'fediverse' | 'bluesky' | 'plain';
  username: string; // kisbetűsítve a fediverse/bluesky esetén
  domain?: string;
}

export interface ParseResult {
  candidates: Candidate[];
  truncated: boolean;
  // Az X archívum following.js fájlja tudomásunk szerint csak számazonosítókat
  // tartalmaz felhasználónevet nem, ezért ezt külön jelezzük.
  warning?: 'x_archive_ids_only';
}

const SITE_URL =
  /^(?:https?:\/\/)?(?:www\.|mobile\.)?(?:twitter\.com|x\.com|instagram\.com|tiktok\.com|threads\.net|bsky\.app\/profile)\/(@?[^/?#\s]+)/i;
const MASTODON_URL = /^https?:\/\/([^/\s]+)\/@([^/?#\s]+)/i;
const FEDI_RE = /^([a-z0-9_.-]+)@([a-z0-9-]+(?:\.[a-z0-9-]+)+)$/i;
const BSKY_RE = /^[a-z0-9-]+(?:\.[a-z0-9-]+)+$/i;
const PLAIN_RE = /^[\w.]{1,64}$/;

// JSON exportokban (pl. Instagram, TikTok) ezek a kulcsok tartalmazzák a nevet.
const USER_KEYS = new Set([
  'value',
  'username',
  'user_name',
  'screen_name',
  'handle',
  'unique_id',
]);

const HEADER_WORDS = new Set([
  'username',
  'handle',
  'name',
  'account',
  'following',
  'screen_name',
]);

function collectStrings(node: unknown, out: string[]): void {
  if (Array.isArray(node)) {
    node.forEach((n) => {
      collectStrings(n, out);
    });
  } else if (node && typeof node === 'object') {
    for (const [key, value] of Object.entries(node)) {
      if (typeof value === 'string' && USER_KEYS.has(key.toLowerCase())) {
        out.push(value);
      } else {
        collectStrings(value, out);
      }
    }
  }
}

export function normalizeToken(
  input: string,
  source: SourceType,
): Candidate | null {
  const raw = input.trim();
  if (!raw || raw.length > 200) return null;

  let t = raw;
  const site = SITE_URL.exec(t);
  if (site?.[1]) {
    t = site[1];
  } else {
    const m = MASTODON_URL.exec(t);
    if (m?.[1] && m[2]) t = `${m[2]}@${m[1]}`;
  }
  t = t.replace(/^@/, '').trim();
  if (!t) return null;

  const fedi = FEDI_RE.exec(t);
  if (fedi?.[1] && fedi[2]) {
    return {
      raw,
      kind: 'fediverse',
      username: fedi[1].toLowerCase(),
      domain: fedi[2].toLowerCase(),
    };
  }

  if (source === 'bluesky') {
    return BSKY_RE.test(t)
      ? { raw, kind: 'bluesky', username: t.toLowerCase() }
      : null;
  }

  if (source !== 'other' && !PLAIN_RE.test(t)) return null;
  return { raw, kind: 'plain', username: t };
}

export function parseInput(
  text: string,
  source: SourceType,
  maxCount = 1000,
): ParseResult {
  const tokens: string[] = [];
  // Az X archívum "window.YTD.following.part0 = [...]" előtagját levágjuk.
  const body = text.trim().replace(/^[^[{]*(?=[[{])/, '');

  if (body.startsWith('{') || body.startsWith('[')) {
    try {
      collectStrings(JSON.parse(body), tokens);
    } catch {
      // nem JSON: megy tovább soronkénti feldolgozásra
    }
  }

  if (tokens.length === 0 && text.includes('"accountId"')) {
    return { candidates: [], truncated: false, warning: 'x_archive_ids_only' };
  }

  if (tokens.length === 0) {
    const splitter = source === 'other' ? /[\n\r,;\t]+/ : /[\s,;]+/;
    tokens.push(...text.split(splitter));
  }

  const seen = new Set<string>();
  const candidates: Candidate[] = [];
  let truncated = false;

  for (const token of tokens) {
    if (HEADER_WORDS.has(token.trim().toLowerCase())) continue;
    const c = normalizeToken(token, source);
    if (!c) continue;
    const key = `${c.kind}:${c.username.toLowerCase()}@${c.domain ?? ''}`;
    if (seen.has(key)) continue;
    seen.add(key);
    if (candidates.length >= maxCount) {
      truncated = true;
      break;
    }
    candidates.push(c);
  }

  return { candidates, truncated };
}
