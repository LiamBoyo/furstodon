import { useLocation } from 'react-router';

import type * as InitialState from '@/flavours/glitch/initial_state';
import { act, fireEvent, render, screen, waitFor } from '@/testing/rendering';

import { makeGroup, makeTray } from '../test_helpers';
import { resetStoryTray } from '../tray_store';

import { StoriesTray } from '.';
import { rememberOpenedStory, returnFocusToTray } from './focus';

const flags = vi.hoisted(() => ({ enabled: true }));
const api = vi.hoisted(() => ({ apiGetStoryTray: vi.fn() }));

vi.mock('flavours/glitch/api/stories', () => api);
vi.mock('flavours/glitch/hooks/useAccount', () => ({
  useAccount: () => undefined,
}));
vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<typeof InitialState>()),
  get furstodonStoriesEnabled() {
    return flags.enabled;
  },
}));

const Path = () => <output>{useLocation().pathname}</output>;

const renderTray = () =>
  render(
    <>
      <StoriesTray />
      <Path />
    </>,
  );

const labels = () =>
  Array.from(document.querySelectorAll('[data-story-author]')).map((item) =>
    item.getAttribute('aria-label'),
  );

const tray = makeTray({
  following: [
    makeGroup('zoe', { z1: true, z2: false }, { tagged: true }),
    makeGroup('ann', { a1: true }),
  ],
  discover: [makeGroup('cat', { c1: false })],
});

describe('StoriesTray', () => {
  beforeEach(() => {
    flags.enabled = true;
    resetStoryTray();
    api.apiGetStoryTray.mockReset().mockResolvedValue(tray);
  });

  it('renders and fetches nothing with the switch off', () => {
    flags.enabled = false;
    const { container } = render(<StoriesTray />);

    expect(container.innerHTML).toBe('');
    expect(api.apiGetStoryTray).not.toHaveBeenCalled();
  });

  it('keeps the order of the server and says what is unseen', async () => {
    renderTray();

    expect(await screen.findByText('Discover')).toBeTruthy();
    expect(labels()).toEqual([
      'Story by zoe, 1 unseen, you are tagged',
      'Story by ann, seen',
      'Story by cat, 1 unseen',
    ]);
  });

  it('opens the first unseen story', async () => {
    renderTray();
    fireEvent.click(await screen.findByRole('button', { name: /zoe/ }));

    expect(screen.getByRole('status').textContent).toBe('/stories/z2');
  });

  it('leaves the discover section out when it is empty', async () => {
    api.apiGetStoryTray.mockResolvedValue(makeTray());
    renderTray();

    expect(await screen.findByRole('link', { name: 'New story' })).toBeTruthy();
    expect(screen.queryByText('Discover')).toBeNull();
  });

  it('is not there at all with nothing to see and no right to post', async () => {
    api.apiGetStoryTray.mockResolvedValue(
      makeTray({ own: { can_post: false } }),
    );
    renderTray();

    await waitFor(() => {
      expect(api.apiGetStoryTray).toHaveBeenCalled();
    });
    expect(screen.queryByRole('region')).toBeNull();
  });

  it('offers both the own story and a new one', async () => {
    api.apiGetStoryTray.mockResolvedValue(
      makeTray({
        own: { stories: [{ id: 'o1', created_at: '', under_review: false }] },
      }),
    );
    renderTray();

    fireEvent.click(
      await screen.findByRole('button', { name: 'Open your story' }),
    );
    expect(screen.getByRole('status').textContent).toBe('/stories/o1');
    expect(screen.getByRole('link', { name: 'New story' })).toBeTruthy();
  });

  it('moves between the avatars with the arrow keys', async () => {
    renderTray();
    const zoe = await screen.findByRole('button', { name: /zoe/ });
    zoe.focus();
    fireEvent.keyDown(zoe, { key: 'ArrowRight' });

    expect(document.activeElement?.getAttribute('data-story-author')).toBe(
      'ann',
    );
  });

  it('takes the focus back after the viewer', async () => {
    resetStoryTray(tray);
    vi.useFakeTimers();
    renderTray();
    rememberOpenedStory('ann');
    returnFocusToTray();
    act(() => {
      vi.runOnlyPendingTimers();
    });
    vi.useRealTimers();

    expect(document.activeElement?.getAttribute('data-story-author')).toBe(
      'ann',
    );
    await Promise.resolve();
  });
});
