// Furstodon: when the events block may appear in the home feed. At most once
// a day: not within 24 hours of the last time it was shown or dismissed. Both
// times live in localStorage; when it cannot be read or written, the block
// stays away.
//
// The decision is taken once per page load and then kept, so the block does
// not vanish from the timeline when the user navigates away and back (which
// would shift the restored scroll position).

export const FEED_BLOCK_INTERVAL_MS = 24 * 60 * 60 * 1000;

export const LAST_SHOWN_KEY = 'furstodon.eventsFeedBlock.lastShownAt';
export const DISMISSED_KEY = 'furstodon.eventsFeedBlock.dismissedAt';

let sessionDecision: boolean | null = null;

const readTime = (key: string) => {
  const value = Number(window.localStorage.getItem(key));
  return Number.isFinite(value) && value > 0 ? value : null;
};

// A time in the future (a changed clock) does not count as recent
const isRecent = (time: number | null, now: number) =>
  time !== null && time <= now && now - time < FEED_BLOCK_INTERVAL_MS;

const decide = (now: number) => {
  try {
    return (
      !isRecent(readTime(LAST_SHOWN_KEY), now) &&
      !isRecent(readTime(DISMISSED_KEY), now)
    );
  } catch {
    return false;
  }
};

/** Whether the block belongs in the timeline during this page load */
export const isFeedBlockAllowed = (now = Date.now()) => {
  sessionDecision ??= decide(now);
  return sessionDecision;
};

const writeTime = (key: string, now: number) => {
  try {
    window.localStorage.setItem(key, now.toString());
    return true;
  } catch {
    return false;
  }
};

/** Call when the block appears with events */
export const markFeedBlockShown = (now = Date.now()) =>
  writeTime(LAST_SHOWN_KEY, now);

/** Call when the user closes the block: gone for this page load, and a day */
export const dismissFeedBlock = (now = Date.now()) => {
  sessionDecision = false;
  return writeTime(DISMISSED_KEY, now);
};

/** Only for tests: forget the decision of this page load */
export const resetFeedBlockSession = () => {
  sessionDecision = null;
};
