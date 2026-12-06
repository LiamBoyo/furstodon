import { normalizeToken, parseInput } from './parse';

describe('normalizeToken', () => {
  it('recognises fediverse handles and Mastodon profile URLs', () => {
    expect(normalizeToken('@Alice@Mastodon.Social', 'other')).toMatchObject({
      kind: 'fediverse',
      username: 'alice',
      domain: 'mastodon.social',
    });
    expect(normalizeToken('https://furry.example/@bob', 'other')).toMatchObject(
      { kind: 'fediverse', username: 'bob', domain: 'furry.example' },
    );
  });

  it('extracts usernames from social profile URLs', () => {
    expect(normalizeToken('https://x.com/carol', 'x')).toMatchObject({
      kind: 'plain',
      username: 'carol',
    });
    expect(
      normalizeToken('https://www.instagram.com/dave.pics/', 'instagram'),
    ).toMatchObject({ kind: 'plain', username: 'dave.pics' });
  });

  it('treats domains as Bluesky handles only for the Bluesky source', () => {
    expect(normalizeToken('erin.bsky.social', 'bluesky')).toMatchObject({
      kind: 'bluesky',
      username: 'erin.bsky.social',
    });
    expect(normalizeToken('not a handle', 'bluesky')).toBeNull();
  });
});

describe('parseInput', () => {
  it('parses a plain list, skipping headers and duplicates', () => {
    const result = parseInput('username\nalice\n@alice\nbob', 'x');
    expect(result.candidates.map((c) => c.username)).toEqual(['alice', 'bob']);
    expect(result.truncated).toBe(false);
  });

  it('reads usernames from an Instagram-style JSON export', () => {
    const json = JSON.stringify({
      relationships_following: [
        {
          string_list_data: [
            { href: 'https://www.instagram.com/alice', value: 'alice' },
          ],
        },
        {
          string_list_data: [
            { href: 'https://www.instagram.com/bob', value: 'bob' },
          ],
        },
      ],
    });
    expect(
      parseInput(json, 'instagram').candidates.map((c) => c.username),
    ).toEqual(['alice', 'bob']);
  });

  it('warns about X archives that only contain numeric IDs', () => {
    const archive =
      'window.YTD.following.part0 = [{"following":{"accountId":"123","userLink":"https://twitter.com/intent/user?user_id=123"}}]';
    expect(parseInput(archive, 'x').warning).toBe('x_archive_ids_only');
  });

  it('truncates after maxCount candidates', () => {
    const result = parseInput('a1 a2 a3', 'x', 2);
    expect(result.candidates).toHaveLength(2);
    expect(result.truncated).toBe(true);
  });
});
