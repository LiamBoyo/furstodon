import { act, fireEvent } from '@testing-library/react';

import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import {
  EventsFeedBlock,
  isFeedBlockEmpty,
  resetFeedBlockEvents,
} from './events_feed_block';
import {
  DISMISSED_KEY,
  LAST_SHOWN_KEY,
  resetFeedBlockSession,
} from './visibility';

const api = vi.hoisted(() => ({ apiGetLocalEvents: vi.fn() }));

vi.mock('flavours/glitch/api/local_events', () => api);

let nextId = 1;

const makeEvent = (
  overrides: Partial<ApiLocalEventJSON> = {},
): ApiLocalEventJSON => {
  const id = (nextId++).toString();

  return {
    id,
    slug: `furmeet-${id}`,
    title: `Furmeet ${id}`,
    short_tag: null,
    description: '',
    starts_at: '2026-12-24T17:30:00.000Z',
    ends_at: null,
    location: '',
    url: null,
    visibility: 'public',
    hidden: false,
    ended: false,
    interested_count: 0,
    going_count: 0,
    participants_count: 0,
    participation: null,
    created_at: '2026-12-01T10:00:00.000Z',
    updated_at: '2026-12-01T10:00:00.000Z',
    account: accountFactoryAPI(),
    followed_attending: null,
    ...overrides,
  };
};

describe('EventsFeedBlock', () => {
  beforeEach(() => {
    window.localStorage.clear();
    resetFeedBlockSession();
    resetFeedBlockEvents();
    api.apiGetLocalEvents.mockReset();
  });

  it('asks for the feed events and shows them as links with the followed count', async () => {
    api.apiGetLocalEvents.mockResolvedValue([
      makeEvent({
        title: 'Midwest FurFest',
        slug: 'mff',
        followed_attending: {
          going_count: 2,
          interested_count: 1,
          accounts: [],
        },
      }),
      makeEvent({ title: 'Furmeet' }),
    ]);

    render(<EventsFeedBlock />);

    const card = await screen.findByRole('link', { name: /Midwest FurFest/ });
    expect(card.getAttribute('href')).toBe('/events/mff');
    expect(card.textContent).toContain('3 accounts you follow');
    expect(
      screen.getByRole('link', { name: 'More events' }).getAttribute('href'),
    ).toBe('/events');
    expect(api.apiGetLocalEvents).toHaveBeenCalledWith({
      scope: 'feed',
      limit: 6,
    });
    expect(window.localStorage.getItem(LAST_SHOWN_KEY)).not.toBeNull();
  });

  it('is a labelled, focusable region with the same box while loading', async () => {
    let resolve: (events: ApiLocalEventJSON[]) => void = () => undefined;
    api.apiGetLocalEvents.mockReturnValue(
      new Promise((_resolve) => {
        resolve = _resolve;
      }),
    );

    render(<EventsFeedBlock />);

    const region = screen.getByRole('region', { name: 'Upcoming events' });
    expect(region.classList.contains('focusable')).toBe(true);
    // Like the follow suggestions: j/k focuses it, Tab goes to its links
    expect(region.getAttribute('tabindex')).toBe('-1');
    expect(region.getAttribute('aria-busy')).toBe('true');

    await act(async () => {
      resolve([makeEvent()]);
      await Promise.resolve();
    });

    // The same element stays in place, only its content fills in
    expect(screen.getByRole('region', { name: 'Upcoming events' })).toBe(
      region,
    );
    expect(region.getAttribute('aria-busy')).toBe('false');
  });

  it('renders nothing without events, and does not count as shown', async () => {
    api.apiGetLocalEvents.mockResolvedValue([]);

    const { container } = render(<EventsFeedBlock />);

    await act(() => Promise.resolve());
    expect(container.innerHTML).toBe('');
    expect(isFeedBlockEmpty()).toBe(true);
    expect(window.localStorage.getItem(LAST_SHOWN_KEY)).toBeNull();
  });

  it('renders nothing when the request fails', async () => {
    api.apiGetLocalEvents.mockRejectedValue(new Error('offline'));

    const { container } = render(<EventsFeedBlock />);

    await act(() => Promise.resolve());
    expect(container.innerHTML).toBe('');
  });

  it('goes away for the day when dismissed', async () => {
    api.apiGetLocalEvents.mockResolvedValue([makeEvent()]);

    const { container } = render(<EventsFeedBlock />);
    fireEvent.click(
      await screen.findByRole('button', { name: 'Hide events for today' }),
    );

    expect(container.innerHTML).toBe('');
    expect(window.localStorage.getItem(DISMISSED_KEY)).not.toBeNull();
  });

  it('fetches only once per page load', async () => {
    api.apiGetLocalEvents.mockResolvedValue([makeEvent({ title: 'Once' })]);

    const { unmount } = render(<EventsFeedBlock />);
    await screen.findByText('Once');
    unmount();

    render(<EventsFeedBlock />);

    expect(screen.getByText('Once')).toBeTruthy();
    expect(api.apiGetLocalEvents).toHaveBeenCalledTimes(1);
  });
});

describe('EventsFeedBlock layout', () => {
  beforeEach(() => {
    window.localStorage.clear();
    resetFeedBlockSession();
    resetFeedBlockEvents();
    api.apiGetLocalEvents.mockReset();
  });

  it('has an All link in the header and a More events card at the end', async () => {
    api.apiGetLocalEvents.mockResolvedValue([makeEvent(), makeEvent()]);

    const { container } = render(<EventsFeedBlock />);

    const more = await screen.findByRole('link', { name: 'More events' });
    expect(more.classList.contains('events-feed-card--more')).toBe(true);
    expect(more.getAttribute('href')).toBe('/events');

    const items = container.querySelectorAll(
      '.events-feed-block__scroller > li',
    );
    expect(items).toHaveLength(3);
    expect(items[2]?.contains(more)).toBe(true);

    const all = screen.getByRole('link', { name: 'All' });
    expect(all.getAttribute('href')).toBe('/events');
    expect(
      container.querySelector('.events-feed-block__header')?.contains(all),
    ).toBe(true);
  });

  it('fills the row with hidden placeholder cards while loading', () => {
    api.apiGetLocalEvents.mockReturnValue(new Promise(() => undefined));

    const { container } = render(<EventsFeedBlock />);

    const scroller = container.querySelector('.events-feed-block__scroller');
    expect(scroller?.getAttribute('aria-hidden')).toBe('true');
    expect(
      scroller?.querySelectorAll('.events-feed-card--placeholder'),
    ).toHaveLength(3);
  });
});
