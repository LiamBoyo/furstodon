import { List } from 'immutable';

import {
  TIMELINE_GAP,
  TIMELINE_SUGGESTIONS,
} from '@/flavours/glitch/actions/timelines';

import {
  FEED_BLOCK_AFTER_POSTS,
  FEED_BLOCK_KEY,
  isFeedBlockTimeline,
  resetFeedBlockAnchors,
  withEventsFeedBlock,
} from './insert';

const state = vi.hoisted(() => ({
  enabled: true,
  allowed: true,
  empty: false,
}));

vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<object>()),
  get furstodonEventsEnabled() {
    return state.enabled;
  },
}));

vi.mock('./visibility', () => ({
  isFeedBlockAllowed: () => state.allowed,
}));

vi.mock('./events_feed_block', () => ({
  EventsFeedBlock: () => null,
  isFeedBlockEmpty: () => state.empty,
}));

const ids = (count: number, from = 1) =>
  List<string | null>(
    Array.from({ length: count }, (_, i) => `post-${i + from}`),
  );

const itemsFor = (statusIds: List<string | null>) =>
  statusIds.map((id, index) => <div key={id ?? `gap-${index}`} />);

const keysOf = (items: List<React.ReactElement> | null) =>
  items?.map((item) => item.key).toArray();

const blockPosition = (statusIds: List<string | null>, timelineId = 'home') =>
  keysOf(
    withEventsFeedBlock(itemsFor(statusIds), statusIds, timelineId),
  )?.indexOf(FEED_BLOCK_KEY);

describe('withEventsFeedBlock', () => {
  beforeEach(() => {
    Object.assign(state, { enabled: true, allowed: true, empty: false });
    resetFeedBlockAnchors();
  });

  it('comes after the twelfth post', () => {
    expect(FEED_BLOCK_AFTER_POSTS).toBe(12);

    const statusIds = ids(40);
    const keys = keysOf(
      withEventsFeedBlock(itemsFor(statusIds), statusIds, 'home'),
    );

    expect(keys).toHaveLength(41);
    expect(keys?.[11]).toBe('post-12');
    expect(keys?.[12]).toBe(FEED_BLOCK_KEY);
    expect(keys?.[13]).toBe('post-13');
  });

  it('keeps every other item and key as it was', () => {
    const statusIds = ids(40);
    const items = itemsFor(statusIds);
    const keys = keysOf(withEventsFeedBlock(items, statusIds, 'home'));

    expect(keys?.filter((key) => key !== FEED_BLOCK_KEY)).toEqual(
      keysOf(items),
    );
  });

  it('counts only posts, not gaps or suggestions', () => {
    const statusIds = ids(5)
      .push(TIMELINE_GAP)
      .push(TIMELINE_SUGGESTIONS)
      .concat(ids(20, 6));

    const keys = keysOf(
      withEventsFeedBlock(itemsFor(statusIds), statusIds, 'home'),
    );

    expect(keys?.[keys.indexOf(FEED_BLOCK_KEY) - 1]).toBe('post-12');
  });

  it('waits until there are enough posts', () => {
    expect(blockPosition(ids(11))).toBe(-1);
    expect(blockPosition(ids(12))).toBe(12);
  });

  it('stays after the same post when newer posts come in on top', () => {
    expect(blockPosition(ids(40, 10))).toBe(12); // after post-21

    const withNewer = ids(9).concat(ids(40, 10));
    const keys = keysOf(
      withEventsFeedBlock(itemsFor(withNewer), withNewer, 'home'),
    );

    expect(keys?.[keys.indexOf(FEED_BLOCK_KEY) - 1]).toBe('post-21');
  });

  it('finds a new place when its post is gone', () => {
    blockPosition(ids(40));

    const reloaded = ids(40, 100);
    const keys = keysOf(
      withEventsFeedBlock(itemsFor(reloaded), reloaded, 'home'),
    );

    expect(keys?.[keys.indexOf(FEED_BLOCK_KEY) - 1]).toBe('post-111');
  });

  it.each(['home', 'community', 'public'])(
    'comes after the twelfth post on the %s timeline',
    (timelineId) => {
      expect(blockPosition(ids(40), timelineId)).toBe(12);
    },
  );

  it.each([
    'explore',
    'account:1',
    'hashtag:furry',
    'hashtag:furry:local',
    'list:1',
    'link:https://example.com/',
    'public:remote',
    'direct',
    'bookmarks',
  ])('stays out of the %s list', (timelineId) => {
    expect(blockPosition(ids(40), timelineId)).toBe(-1);
  });

  it('keeps a separate place on each timeline', () => {
    blockPosition(ids(40), 'home'); // after post-12 on home
    blockPosition(ids(40, 100), 'public'); // after post-111 on public

    // post-5 … post-44: counted afresh, the twelfth post would be post-16
    const home = ids(40, 5);
    const keys = keysOf(withEventsFeedBlock(itemsFor(home), home, 'home'));
    // Home still finds its own post-12, untouched by the public timeline
    expect(keys?.[keys.indexOf(FEED_BLOCK_KEY) - 1]).toBe('post-12');
  });

  it('stays out when switched off, not allowed today or empty', () => {
    state.enabled = false;
    expect(blockPosition(ids(40))).toBe(-1);

    Object.assign(state, { enabled: true, allowed: false });
    expect(blockPosition(ids(40))).toBe(-1);

    Object.assign(state, { allowed: true, empty: true });
    expect(blockPosition(ids(40))).toBe(-1);
  });

  it('passes no items through', () => {
    expect(withEventsFeedBlock(null, ids(40), 'public')).toBeNull();
    expect(withEventsFeedBlock(null, ids(40), 'home')).toBeNull();
  });
});

describe('isFeedBlockTimeline', () => {
  it.each([
    'home',
    'community',
    'community:media',
    'public',
    'public:media',
    'public:allow_local_only',
    'public:allow_local_only:media',
  ])('takes %s', (timelineId) => {
    expect(isFeedBlockTimeline(timelineId)).toBe(true);
  });

  it.each([
    undefined,
    '',
    'explore',
    'public:remote',
    'public:remote:media',
    'public:local',
    'account:1',
    'account:1:with_replies',
    'hashtag:furry',
    'list:1',
    'homes',
  ])('leaves out %s', (timelineId) => {
    expect(isFeedBlockTimeline(timelineId)).toBe(false);
  });
});
