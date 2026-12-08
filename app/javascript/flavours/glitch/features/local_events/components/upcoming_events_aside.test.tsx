import { IntlProvider } from 'react-intl';

import { MemoryRouter } from 'react-router';

import { render, screen } from '@testing-library/react';

import { IdentityContext } from '@/flavours/glitch/identity_context';
import type * as InitialState from '@/flavours/glitch/initial_state';

import { UpcomingEventsAside } from './upcoming_events_aside';

const state = vi.hoisted(() => ({ eventsEnabled: true, narrow: false }));

vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<typeof InitialState>()),
  get furstodonEventsEnabled() {
    return state.eventsEnabled;
  },
}));

vi.mock('flavours/glitch/features/ui/hooks/useBreakpoint', () => ({
  useBreakpoint: () => state.narrow,
}));

vi.mock('flavours/glitch/api/local_events', () => ({
  apiGetLocalEvents: vi.fn(() => Promise.resolve([])),
}));

const renderAt = (path: string, { signedIn = true } = {}) =>
  render(
    <MemoryRouter initialEntries={[path]}>
      <IntlProvider locale='en'>
        <IdentityContext.Provider
          value={{
            signedIn,
            accountId: signedIn ? '1' : undefined,
            disabledAccountId: undefined,
            permissions: 0,
          }}
        >
          <UpcomingEventsAside className='aside' />
        </IdentityContext.Provider>
      </IntlProvider>
    </MemoryRouter>,
  );

describe('UpcomingEventsAside', () => {
  beforeEach(() => {
    state.eventsEnabled = true;
    state.narrow = false;
  });

  it('shows the card on /home on wide screens', async () => {
    const { container } = renderAt('/home');

    expect(container.querySelector('aside.aside')).not.toBeNull();
    expect(
      await screen.findByRole('heading', { name: 'Upcoming events' }),
    ).toBeDefined();
  });

  it('is hidden on narrow screens', () => {
    state.narrow = true;

    const { container } = renderAt('/home');

    expect(container.querySelector('aside')).toBeNull();
  });

  it.each(['/public/local', '/explore', '/notifications', '/bookmarks'])(
    'shows the card on the main view %s too',
    (path) => {
      const { container } = renderAt(path);

      expect(container.querySelector('aside.aside')).not.toBeNull();
    },
  );

  it.each(['/events', '/events/mff', '/@fox', '/@fox/109876543210'])(
    'is hidden on %s',
    (path) => {
      const { container } = renderAt(path);

      expect(container.querySelector('aside')).toBeNull();
    },
  );

  it('is hidden when local events are switched off', () => {
    state.eventsEnabled = false;

    const { container } = renderAt('/home');

    expect(container.querySelector('aside')).toBeNull();
  });

  it('is hidden for logged-out visitors', () => {
    const { container } = renderAt('/home', { signedIn: false });

    expect(container.querySelector('aside')).toBeNull();
  });
});
