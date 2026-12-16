import { makeGroup, makeTray } from './test_helpers';
import {
  getStoryTray,
  loadStoryTray,
  markStorySeen,
  removeStoryFromTray,
  resetStoryTray,
} from './tray_store';

const api = vi.hoisted(() => ({ apiGetStoryTray: vi.fn() }));
vi.mock('flavours/glitch/api/stories', () => api);

const tray = makeTray({
  following: [makeGroup('ann', { a1: false, a2: false })],
  discover: [makeGroup('cat', { c1: false })],
});

describe('stories tray store', () => {
  beforeEach(() => {
    api.apiGetStoryTray.mockReset().mockResolvedValue(tray);
    resetStoryTray();
  });

  it('fetches at most once per interval unless forced', async () => {
    await Promise.all([loadStoryTray(), loadStoryTray()]);
    await loadStoryTray();
    expect(api.apiGetStoryTray).toHaveBeenCalledTimes(1);

    await loadStoryTray({ force: true });
    expect(api.apiGetStoryTray).toHaveBeenCalledTimes(2);
  });

  it('keeps the old tray when a refresh fails', async () => {
    resetStoryTray(tray);
    api.apiGetStoryTray.mockRejectedValue(new Error('offline'));

    await loadStoryTray({ force: true });
    expect(getStoryTray()).toBe(tray);
  });

  it('marks stories as seen without moving their author', () => {
    resetStoryTray(tray);
    markStorySeen('a1');
    markStorySeen('a1');

    expect(getStoryTray()?.following[0]).toMatchObject({
      unseen_count: 1,
      stories: [
        { id: 'a1', seen: true },
        { id: 'a2', seen: false },
      ],
    });
  });

  it('drops an author with the last story', () => {
    resetStoryTray(tray);
    removeStoryFromTray('c1');
    removeStoryFromTray('a1');

    expect(getStoryTray()?.discover).toEqual([]);
    expect(getStoryTray()?.following[0]?.unseen_count).toBe(1);
  });
});
