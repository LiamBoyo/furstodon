import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import { UpcomingEventsCard } from './upcoming_events_card';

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
    ...overrides,
  };
};

describe('UpcomingEventsCard', () => {
  beforeEach(() => {
    api.apiGetLocalEvents.mockReset();
  });

  it('asks for the next five upcoming events', async () => {
    api.apiGetLocalEvents.mockResolvedValue([]);

    render(<UpcomingEventsCard />);

    await screen.findByText('No upcoming events.');
    expect(api.apiGetLocalEvents).toHaveBeenCalledWith(
      { scope: 'upcoming', limit: 5 },
      expect.any(AbortSignal),
    );
  });

  it('lists each event with its name, date and number of interested people', async () => {
    api.apiGetLocalEvents.mockResolvedValue([
      makeEvent({
        slug: 'oszi-furmeet',
        title: 'Őszi furmeet',
        starts_at: '2026-12-24T17:30:00.000Z',
        interested_count: 2,
        going_count: 1,
        participants_count: 3,
      }),
      makeEvent({ title: 'Board games', participants_count: 1 }),
    ]);

    render(<UpcomingEventsCard />);

    const link = await screen.findByRole('link', { name: 'Őszi furmeet' });
    expect(link.getAttribute('href')).toBe('/events/oszi-furmeet');

    const items = screen.getAllByRole('listitem');
    expect(items).toHaveLength(2);

    const first = items[0];
    expect(first?.textContent).toContain('3 interested');
    const time = first?.querySelector('time');
    expect(time?.getAttribute('dateTime')).toBe('2026-12-24T17:30:00.000Z');
    expect(time?.textContent).not.toBe('');

    expect(items[1]?.textContent).toContain('1 interested');
  });

  it('shows at most five events', async () => {
    api.apiGetLocalEvents.mockResolvedValue(
      Array.from({ length: 7 }, () => makeEvent()),
    );

    render(<UpcomingEventsCard />);

    await screen.findAllByRole('listitem');
    expect(screen.getAllByRole('listitem')).toHaveLength(5);
  });

  it('has a heading and an "All events" link', async () => {
    api.apiGetLocalEvents.mockResolvedValue([makeEvent()]);

    render(<UpcomingEventsCard />);

    expect(
      screen.getByRole('heading', { name: 'Upcoming events' }),
    ).toBeDefined();
    expect(
      screen.getByRole('link', { name: 'All events' }).getAttribute('href'),
    ).toBe('/events');
    expect(
      screen.getByRole('region', { name: 'Upcoming events' }),
    ).toBeDefined();

    await screen.findAllByRole('listitem');
  });

  it('shows an empty state when there are no events', async () => {
    api.apiGetLocalEvents.mockResolvedValue([]);

    render(<UpcomingEventsCard />);

    expect(await screen.findByText('No upcoming events.')).toBeDefined();
    expect(screen.queryAllByRole('listitem')).toHaveLength(0);
  });

  it('leaves itself out when loading fails', async () => {
    api.apiGetLocalEvents.mockRejectedValue(new Error('boom'));

    const { container } = render(<UpcomingEventsCard />);

    await vi.waitFor(() => {
      expect(container.querySelector('.upcoming-events-card')).toBeNull();
    });
  });
});

describe('UpcomingEventsCard followed attending', () => {
  it('shows which followed accounts take part', async () => {
    api.apiGetLocalEvents.mockResolvedValue([
      makeEvent({
        followed_attending: {
          going_count: 0,
          interested_count: 1,
          accounts: [
            {
              status: 'interested',
              account: accountFactoryAPI({ display_name: 'ThunderWolf' }),
            },
          ],
        },
      }),
      makeEvent({ followed_attending: null }),
    ]);

    const { container } = render(<UpcomingEventsCard />);

    await screen.findByText('ThunderWolf');
    const followed = container.querySelectorAll('.followed-attending');
    expect(followed).toHaveLength(1);
    expect(followed[0]?.textContent).toBe('ThunderWolf is interested');
  });
});
