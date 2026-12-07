import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import { EventListItem } from './event_list_item';

const makeEvent = (
  overrides: Partial<ApiLocalEventJSON> = {},
): ApiLocalEventJSON => ({
  id: '1',
  slug: 'mff',
  title: 'Midwest FurFest',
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
});

describe('EventListItem short name', () => {
  it('shows the short name next to the title, outside the link', () => {
    render(
      <ul>
        <EventListItem event={makeEvent({ short_tag: 'MFF' })} />
      </ul>,
    );

    const link = screen.getByRole('link', { name: 'Midwest FurFest' });
    const shortTag = screen.getByText('MFF');

    expect(link.contains(shortTag)).toBe(false);
    expect(link.parentElement?.contains(shortTag)).toBe(true);
  });

  it('shows nothing extra without a short name', () => {
    const { container } = render(
      <ul>
        <EventListItem event={makeEvent()} />
      </ul>,
    );

    expect(container.querySelector('.local-event__short-tag')).toBeNull();
  });
});
