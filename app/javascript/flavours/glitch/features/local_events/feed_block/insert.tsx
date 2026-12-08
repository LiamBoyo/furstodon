// Furstodon: puts the events block into the home, local and federated
// timelines (see isFeedBlockTimeline), after the
// FEED_BLOCK_AFTER_POSTS-th post. StatusList calls this once, after it has
// built its items, so the items, their keys and LoadGap's neighbours stay as
// they are; the timeline state, reducer and API are not touched.
//
// The block is tied to the id of that post, not to the index: posts that
// stream in on top move it along with the posts around it instead of pushing
// a different post above it.

import type { ReactElement } from 'react';

import type { List } from 'immutable';

import { isNonStatusId } from 'flavours/glitch/actions/timelines_typed';
import { furstodonEventsEnabled } from 'flavours/glitch/initial_state';

import { EventsFeedBlock, isFeedBlockEmpty } from './events_feed_block';
import { isFeedBlockAllowed } from './visibility';

/** The block comes after this many posts (gaps and suggestions not counted) */
export const FEED_BLOCK_AFTER_POSTS = 12;

export const FEED_BLOCK_KEY = 'furstodon-events-feed';

// The timelines that get the block: home, local (community) and federated
// (public), also with their "media only" and "allow local-only" settings.
// Not Explore, profiles, hashtags, lists or the remote-only timeline.
const FEED_BLOCK_TIMELINES = new Set([
  'home',
  'community',
  'community:media',
  'public',
  'public:media',
  'public:allow_local_only',
  'public:allow_local_only:media',
]);

/** Whether the block belongs in the status list with this timeline id */
export const isFeedBlockTimeline = (timelineId: string | undefined) =>
  timelineId !== undefined && FEED_BLOCK_TIMELINES.has(timelineId);

// timeline id => id of the post the block follows
const anchors = new Map<string, string>();

const anchorIndex = (statusIds: List<string | null>, timelineId: string) => {
  const anchor = anchors.get(timelineId);

  if (anchor !== undefined) {
    const index = statusIds.indexOf(anchor);
    if (index >= 0) return index;
  }

  let posts = 0;

  for (let index = 0; index < statusIds.size; index++) {
    const id = statusIds.get(index);
    if (id === undefined || id === null || isNonStatusId(id)) continue;

    posts += 1;

    if (posts === FEED_BLOCK_AFTER_POSTS) {
      anchors.set(timelineId, id);
      return index;
    }
  }

  return -1;
};

/**
 * The status list items with the events block after the anchor post, or
 * unchanged when the block does not belong there. Items must map one to one
 * to statusIds.
 */
export const withEventsFeedBlock = <T extends List<ReactElement> | null>(
  items: T,
  statusIds: List<string | null>,
  timelineId: string,
): T => {
  if (!items || !isFeedBlockTimeline(timelineId) || !furstodonEventsEnabled)
    return items;
  if (isFeedBlockEmpty() || !isFeedBlockAllowed()) return items;

  const index = anchorIndex(statusIds, timelineId);
  if (index < 0) return items;

  return items.insert(index + 1, <EventsFeedBlock key={FEED_BLOCK_KEY} />) as T;
};

/** Only for tests */
export const resetFeedBlockAnchors = () => {
  anchors.clear();
};
