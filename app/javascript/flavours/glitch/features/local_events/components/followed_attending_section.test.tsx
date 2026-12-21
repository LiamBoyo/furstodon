import { fireEvent } from '@testing-library/react';

import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import { FollowedAttendingSection } from './followed_attending_section';

const api = vi.hoisted(() => ({
  apiGetLocalEventFollowedParticipants: vi.fn(),
}));

vi.mock('flavours/glitch/api/local_events', () => api);

const fox = accountFactoryAPI({
  id: '1',
  acct: 'fox',
  display_name: 'FastFox',
});
const wolf = accountFactoryAPI({
  id: '2',
  acct: 'wolf',
  display_name: 'ThunderWolf',
});
const otter = accountFactoryAPI({
  id: '3',
  acct: 'otter',
  display_name: 'SleepyOtter',
});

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
  followed_attending: {
    going_count: 2,
    interested_count: 1,
    accounts: [
      { status: 'going', account: fox },
      { status: 'going', account: wolf },
    ],
  },
  ...overrides,
});

describe('FollowedAttendingSection', () => {
  beforeEach(() => {
    api.apiGetLocalEventFollowedParticipants.mockReset();
  });

  it('opens and closes the full list with statuses', async () => {
    api.apiGetLocalEventFollowedParticipants.mockResolvedValue([
      { status: 'going', account: fox },
      { status: 'going', account: wolf },
      { status: 'interested', account: otter },
    ]);

    render(<FollowedAttendingSection event={makeEvent()} />);

    const more = screen.getByRole('button', {
      name: '1 other account you follow',
    });
    expect(more.getAttribute('aria-expanded')).toBe('false');

    fireEvent.click(more);

    expect(await screen.findByText('SleepyOtter')).toBeTruthy();
    expect(screen.getByText('Interested')).toBeTruthy();
    expect(more.getAttribute('aria-expanded')).toBe('true');
    expect(api.apiGetLocalEventFollowedParticipants).toHaveBeenCalledWith(
      'mff',
      expect.any(AbortSignal),
    );

    fireEvent.click(more);

    expect(screen.queryByText('SleepyOtter')).toBeNull();
  });

  it('can try again after an error', async () => {
    api.apiGetLocalEventFollowedParticipants
      .mockRejectedValueOnce(new Error('offline'))
      .mockResolvedValueOnce([{ status: 'interested', account: otter }]);

    render(<FollowedAttendingSection event={makeEvent()} />);

    const more = screen.getByRole('button', {
      name: '1 other account you follow',
    });
    fireEvent.click(more);
    await screen.findByText('The list could not be loaded.');

    fireEvent.click(more);

    expect(await screen.findByText('SleepyOtter')).toBeTruthy();
  });

  it('shows nothing without followed participants', () => {
    const { container } = render(
      <FollowedAttendingSection
        event={makeEvent({ followed_attending: null })}
      />,
    );

    expect(container.textContent).toBe('');
  });
});
