import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import type * as InitialState from '@/flavours/glitch/initial_state';
import type { Account } from '@/flavours/glitch/models/account';
import { createAccountFromServerJSON } from '@/flavours/glitch/models/account';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen, waitFor } from '@/testing/rendering';

import { ProfileEventsSection } from './profile_events_section';

interface State {
  eventsEnabled: boolean;
  me: string | null;
  account: Account | undefined;
}

const state = vi.hoisted<State>(() => ({
  eventsEnabled: true,
  me: '999',
  account: undefined,
}));

const api = vi.hoisted(() => ({ apiGetAccountLocalEvents: vi.fn() }));

vi.mock('flavours/glitch/api/local_events', () => api);

vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<typeof InitialState>()),
  get furstodonEventsEnabled() {
    return state.eventsEnabled;
  },
}));

vi.mock('flavours/glitch/hooks/useAccount', () => ({
  useAccount: () => state.account,
}));

vi.mock('flavours/glitch/hooks/useAccountId', () => ({
  useCurrentAccountId: () => state.me,
}));

const makeEvent = (
  overrides: Partial<ApiLocalEventJSON> = {},
): ApiLocalEventJSON => ({
  id: '1',
  slug: 'furmeet',
  title: 'Furmeet',
  short_tag: null,
  description: '',
  starts_at: '2026-12-24T17:30:00.000Z',
  ends_at: null,
  location: '',
  url: null,
  visibility: 'public',
  hidden: false,
  ended: false,
  interested_count: 1,
  going_count: 0,
  participants_count: 1,
  participation: null,
  profile_participation: 'interested',
  created_at: '2026-12-01T10:00:00.000Z',
  updated_at: '2026-12-01T10:00:00.000Z',
  account: accountFactoryAPI(),
  ...overrides,
});

describe('ProfileEventsSection', () => {
  beforeEach(() => {
    state.eventsEnabled = true;
    state.me = '999';
    state.account = createAccountFromServerJSON(
      accountFactoryAPI({ id: '1', acct: 'alice' }),
    );
    api.apiGetAccountLocalEvents.mockReset();
  });

  it('lists the events with a link, the date and the account’s status', async () => {
    api.apiGetAccountLocalEvents.mockResolvedValue([
      makeEvent({ id: '1', slug: 'mff', title: 'MFF 2026' }),
      makeEvent({
        id: '2',
        slug: 'eurofurence',
        title: 'Eurofurence',
        profile_participation: 'going',
      }),
    ]);

    render(<ProfileEventsSection accountId='1' />);

    await screen.findByRole('heading', { name: 'Events' });
    expect(api.apiGetAccountLocalEvents).toHaveBeenCalledWith(
      '1',
      expect.any(AbortSignal),
    );
    expect(
      screen.getByRole('link', { name: 'MFF 2026' }).getAttribute('href'),
    ).toBe('/events/mff');
    expect(
      screen.getByRole('link', { name: 'Eurofurence' }).getAttribute('href'),
    ).toBe('/events/eurofurence');
    screen.getByText('Interested');
    screen.getByText('Going');
  });

  it('renders nothing when the account has no events to show', async () => {
    api.apiGetAccountLocalEvents.mockResolvedValue([]);

    const { container } = render(<ProfileEventsSection accountId='1' />);

    await waitFor(() => {
      expect(api.apiGetAccountLocalEvents).toHaveBeenCalled();
    });
    expect(container.innerHTML).toBe('');
  });

  it('renders nothing when loading fails', async () => {
    api.apiGetAccountLocalEvents.mockRejectedValue(new Error('500'));

    const { container } = render(<ProfileEventsSection accountId='1' />);

    await waitFor(() => {
      expect(api.apiGetAccountLocalEvents).toHaveBeenCalled();
    });
    expect(container.innerHTML).toBe('');
  });

  it.each([
    ['events are switched off', () => (state.eventsEnabled = false)],
    ['the viewer is logged out', () => (state.me = null)],
    [
      'the account is remote',
      () =>
        (state.account = createAccountFromServerJSON(
          accountFactoryAPI({ id: '1', acct: 'alice@example.com' }),
        )),
    ],
  ])('does not ask the server when %s', (_, setUp) => {
    setUp();

    const { container } = render(<ProfileEventsSection accountId='1' />);

    expect(container.innerHTML).toBe('');
    expect(api.apiGetAccountLocalEvents).not.toHaveBeenCalled();
  });
});
