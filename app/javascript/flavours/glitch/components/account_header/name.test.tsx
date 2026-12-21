import { Map as ImmutableMap } from 'immutable';

import type { Account } from '@/flavours/glitch/models/account';
import { createAccountFromServerJSON } from '@/flavours/glitch/models/account';
import type * as StoreModule from '@/flavours/glitch/store';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import { AccountName } from './name';

let mockAccount: Account | undefined;

vi.mock('@/flavours/glitch/hooks/useAccount', () => ({
  useAccount: () => mockAccount,
}));
vi.mock('@/flavours/glitch/hooks/useRelationship', () => ({
  useRelationship: () => undefined,
}));
vi.mock('@/flavours/glitch/store', async (importOriginal) => ({
  ...(await importOriginal<typeof StoreModule>()),
  useAppSelector: (selector: (state: unknown) => unknown) =>
    selector({
      meta: ImmutableMap({ me: '999', domain: 'furstodon.example' }),
    }),
}));
vi.mock('./badges', () => ({ AccountBadges: () => null }));

const makeAccount = (badge_level: 'unverified' | 'user' | 'organization') =>
  createAccountFromServerJSON({
    ...accountFactoryAPI({ id: '1', display_name: 'Alice', acct: 'alice' }),
    badge_level,
  });

describe('AccountName verification badge', () => {
  it('shows the badge in the profile heading, after the name', () => {
    mockAccount = makeAccount('user');
    render(<AccountName accountId='1' />);

    const heading = screen.getByRole('heading', { level: 1 });
    const badge = screen.getByRole('img', { name: 'Verified user' });

    expect(heading.contains(badge)).toBe(true);
    expect(heading.lastElementChild).toBe(badge);
    expect(heading.textContent).toContain('Alice');
    expect(badge.getAttribute('src')).toBe('/furstodon/verified_user.png');
  });

  it('shows no badge for unverified accounts', () => {
    mockAccount = makeAccount('unverified');
    const { container } = render(<AccountName accountId='1' />);

    expect(screen.getByRole('heading', { level: 1 }).textContent).toContain(
      'Alice',
    );
    expect(container.querySelector('.verified-badge')).toBeNull();
  });
});

describe('AccountName name tag', () => {
  it('shows an event tag as a real link in the profile heading', () => {
    mockAccount = createAccountFromServerJSON({
      ...accountFactoryAPI({ id: '1', display_name: 'Alice', acct: 'alice' }),
      name_tag: { text: 'MFF', event_slug: 'mff' },
    });
    render(<AccountName accountId='1' />);

    const heading = screen.getByRole('heading', { level: 1 });
    const link = screen.getByRole('link', { name: '🔜 MFF' });

    expect(heading.contains(link)).toBe(true);
    expect(link.tagName).toBe('A');
    expect(link.getAttribute('href')).toBe('/events/mff');
  });
});

describe('AccountName commission status', () => {
  it('shows the status next to the heading, not inside it', () => {
    mockAccount = createAccountFromServerJSON({
      ...accountFactoryAPI({ id: '1', display_name: 'Alice', acct: 'alice' }),
      commission: { status: 'open', note: 'Sketches', url: null },
    });
    render(<AccountName accountId='1' />);

    const heading = screen.getByRole('heading', { level: 1 });
    const button = screen.getByRole('button', { name: 'Commissions: open' });

    expect(heading.contains(button)).toBe(false);
    expect(heading.parentElement?.contains(button)).toBe(true);
  });

  it('shows nothing without a status', () => {
    mockAccount = createAccountFromServerJSON({
      ...accountFactoryAPI({ id: '1', display_name: 'Alice', acct: 'alice' }),
    });
    const { container } = render(<AccountName accountId='1' />);

    expect(container.querySelector('.commission-badge')).toBeNull();
  });
});
