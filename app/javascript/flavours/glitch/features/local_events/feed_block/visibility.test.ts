import {
  DISMISSED_KEY,
  FEED_BLOCK_INTERVAL_MS,
  LAST_SHOWN_KEY,
  dismissFeedBlock,
  isFeedBlockAllowed,
  markFeedBlockShown,
  resetFeedBlockSession,
} from './visibility';

const NOW = Date.UTC(2026, 11, 8, 12);
const HOUR = 60 * 60 * 1000;

describe('events feed block visibility', () => {
  beforeEach(() => {
    window.localStorage.clear();
    resetFeedBlockSession();
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('is allowed when it was never shown or dismissed', () => {
    expect(isFeedBlockAllowed(NOW)).toBe(true);
  });

  it('waits a day after it was shown', () => {
    window.localStorage.setItem(LAST_SHOWN_KEY, (NOW - 23 * HOUR).toString());
    expect(isFeedBlockAllowed(NOW)).toBe(false);

    resetFeedBlockSession();
    window.localStorage.setItem(
      LAST_SHOWN_KEY,
      (NOW - FEED_BLOCK_INTERVAL_MS).toString(),
    );
    expect(isFeedBlockAllowed(NOW)).toBe(true);
  });

  it('waits a day after it was dismissed', () => {
    window.localStorage.setItem(DISMISSED_KEY, (NOW - HOUR).toString());

    expect(isFeedBlockAllowed(NOW)).toBe(false);
  });

  it('ignores times in the future and garbage', () => {
    window.localStorage.setItem(LAST_SHOWN_KEY, (NOW + HOUR).toString());
    window.localStorage.setItem(DISMISSED_KEY, 'yesterday');

    expect(isFeedBlockAllowed(NOW)).toBe(true);
  });

  it('keeps its decision for the page load once shown', () => {
    expect(isFeedBlockAllowed(NOW)).toBe(true);

    markFeedBlockShown(NOW);

    expect(window.localStorage.getItem(LAST_SHOWN_KEY)).toBe(NOW.toString());
    expect(isFeedBlockAllowed(NOW + HOUR)).toBe(true);

    resetFeedBlockSession(); // a new page load
    expect(isFeedBlockAllowed(NOW + HOUR)).toBe(false);
  });

  it('goes away at once when dismissed', () => {
    expect(isFeedBlockAllowed(NOW)).toBe(true);

    dismissFeedBlock(NOW);

    expect(isFeedBlockAllowed(NOW)).toBe(false);
    expect(window.localStorage.getItem(DISMISSED_KEY)).toBe(NOW.toString());
  });

  it('stays away when localStorage throws', () => {
    vi.spyOn(Storage.prototype, 'getItem').mockImplementation(() => {
      throw new Error('SecurityError');
    });
    vi.spyOn(Storage.prototype, 'setItem').mockImplementation(() => {
      throw new Error('QuotaExceededError');
    });

    expect(isFeedBlockAllowed(NOW)).toBe(false);
    expect(markFeedBlockShown(NOW)).toBe(false);
    expect(dismissFeedBlock(NOW)).toBe(false);
  });
});
