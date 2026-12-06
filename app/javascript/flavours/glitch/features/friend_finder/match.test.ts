import { findMatches, scoreCandidate } from './match';
import type { ApiAccountLite } from './match';
import type { Candidate } from './parse';

const account = (overrides: Partial<ApiAccountLite>): ApiAccountLite => ({
  id: '1',
  acct: 'someone',
  username: 'someone',
  display_name: '',
  note: '',
  url: '',
  avatar: '',
  fields: [],
  ...overrides,
});

const plain = (username: string): Candidate => ({
  raw: username,
  kind: 'plain',
  username,
});

describe('scoreCandidate', () => {
  it('rates a bio mention as likely', () => {
    const a = account({ note: '<p>Also on <a href="#">x.com/alice</a></p>' });
    expect(scoreCandidate(plain('alice'), a, 'furstodon.example')).toBe('high');
  });

  it('rates an exact username match as possible', () => {
    const a = account({ username: 'Alice', acct: 'Alice' });
    expect(scoreCandidate(plain('alice'), a, 'furstodon.example')).toBe(
      'medium',
    );
  });

  it('rates a partial match as unsure and ignores short needles', () => {
    expect(
      scoreCandidate(
        plain('alice'),
        account({ username: 'alice_art' }),
        'furstodon.example',
      ),
    ).toBe('low');
    expect(
      scoreCandidate(
        plain('al'),
        account({ username: 'alfred' }),
        'furstodon.example',
      ),
    ).toBeNull();
  });

  it('matches local fediverse handles without a domain in acct', () => {
    const c: Candidate = {
      raw: 'bob@furstodon.example',
      kind: 'fediverse',
      username: 'bob',
      domain: 'furstodon.example',
    };
    expect(
      scoreCandidate(c, account({ acct: 'bob' }), 'furstodon.example'),
    ).toBe('high');
  });
});

describe('findMatches', () => {
  it('keeps the best match per account and survives failed searches', async () => {
    const search = vi.fn((q: string) =>
      q === 'broken'
        ? Promise.reject(new Error('boom'))
        : Promise.resolve([
            account({ id: '7', username: 'alice', acct: 'alice' }),
          ]),
    );

    const result = await findMatches(
      [plain('broken'), plain('alice'), plain('alic')],
      { search, localDomain: 'furstodon.example', delayMs: 0 },
    );

    expect(search).toHaveBeenCalledTimes(3);
    expect(result).toHaveLength(1);
    expect(result[0]?.confidence).toBe('medium');
  });
});
