// Furstodon: the stories tray, kept outside the components so that the tray,
// the viewer and the editor share it. Nothing is ever reordered here: the
// server decides the order.

import { useSyncExternalStore } from 'react';

import { apiGetStoryTray } from 'flavours/glitch/api/stories';
import type {
  ApiStoryTrayGroupJSON,
  ApiStoryTrayJSON,
} from 'flavours/glitch/api_types/stories';

/** How often coming back to the page may fetch the tray again */
export const TRAY_REFRESH_INTERVAL = 2 * 60 * 1000;

let tray: ApiStoryTrayJSON | null = null;
let fetchedAt = -Infinity;
let request: Promise<ApiStoryTrayJSON | null> | null = null;
const listeners = new Set<() => void>();

const setTray = (next: ApiStoryTrayJSON | null) => {
  tray = next;
  listeners.forEach((listener) => {
    listener();
  });
};

const subscribe = (listener: () => void) => {
  listeners.add(listener);
  return () => listeners.delete(listener);
};

export const getStoryTray = () => tray;

export const useStoryTray = () => useSyncExternalStore(subscribe, getStoryTray);

/** Fetches the tray, at most once per interval unless forced */
export const loadStoryTray = ({ force = false } = {}) => {
  if (request && !force) return request;
  if (!force && Date.now() - fetchedAt < TRAY_REFRESH_INTERVAL) {
    return Promise.resolve(tray);
  }

  const current = apiGetStoryTray()
    .then((next) => {
      // A newer forced request wins
      if (request === current) {
        fetchedAt = Date.now();
        setTray(next);
      }
      return next;
    })
    .catch(() => tray)
    .finally(() => {
      if (request === current) request = null;
    });
  request = current;

  return current;
};

const mapGroups = (
  update: (group: ApiStoryTrayGroupJSON) => ApiStoryTrayGroupJSON,
) => {
  if (!tray) return;

  const apply = (groups: ApiStoryTrayGroupJSON[]) =>
    groups.map(update).filter(({ stories }) => stories.length > 0);

  setTray({
    ...tray,
    following: apply(tray.following),
    discover: apply(tray.discover),
  });
};

export const markStorySeen = (id: string) => {
  mapGroups((group) => {
    if (!group.stories.some((story) => story.id === id && !story.seen)) {
      return group;
    }
    return {
      ...group,
      unseen_count: Math.max(group.unseen_count - 1, 0),
      stories: group.stories.map((story) =>
        story.id === id ? { ...story, seen: true } : story,
      ),
    };
  });
};

/** Forgets a story that is gone: expired, deleted or no longer visible */
export const removeStoryFromTray = (id: string) => {
  mapGroups((group) => {
    const stories = group.stories.filter((story) => story.id !== id);
    if (stories.length === group.stories.length) return group;

    return {
      ...group,
      stories,
      unseen_count: stories.filter(({ seen }) => !seen).length,
    };
  });

  if (tray?.own.stories.some((story) => story.id === id)) {
    setTray({
      ...tray,
      own: {
        ...tray.own,
        stories: tray.own.stories.filter((story) => story.id !== id),
      },
    });
  }
};

/** Only for tests */
export const resetStoryTray = (next: ApiStoryTrayJSON | null = null) => {
  request = null;
  fetchedAt = next ? Date.now() : -Infinity;
  setTray(next);
};
