// Furstodon: loads stories for the viewer and keeps them while their signed
// image address is good. The address dies after a minute by default, so a
// story shown later than that is fetched again.

import { isAxiosError } from 'axios';

import { apiGetStory, apiGetStoryMedia } from 'flavours/glitch/api/stories';
import type { ApiStoryJSON } from 'flavours/glitch/api_types/stories';

const DEFAULT_LIFETIME = 60;
/** Refresh after this share of the address's lifetime: 45 of 60 seconds */
const FRESH_SHARE = 0.75;

export interface LoadedStory {
  story: ApiStoryJSON;
  imageSrc: string | null;
}

interface Entry extends LoadedStory {
  fetchedAt: number;
}

export const isGone = (error: unknown) =>
  isAxiosError(error) && error.response?.status === 404;

export const createStoryLoader = () => {
  const entries = new Map<string, Entry>();
  const requests = new Map<string, Promise<LoadedStory>>();
  let open = true;

  const forget = (id: string) => {
    const src = entries.get(id)?.imageSrc;
    if (src?.startsWith('blob:')) URL.revokeObjectURL(src);
    entries.delete(id);
  };

  const peek = (id: string): LoadedStory | undefined => {
    const entry = entries.get(id);
    if (!entry) return undefined;

    const lifetime = entry.story.image_url_expires_in ?? DEFAULT_LIFETIME;
    return Date.now() - entry.fetchedAt < lifetime * 1000 * FRESH_SHARE
      ? entry
      : undefined;
  };

  const fetchStory = async (id: string): Promise<LoadedStory> => {
    const fetchedAt = Date.now();
    const story = await apiGetStory(id);
    let imageSrc = story.image_url ?? null;

    if (story.kind === 'image' && !imageSrc && story.media_path) {
      imageSrc = URL.createObjectURL(await apiGetStoryMedia(story.media_path));
    }

    forget(id);
    const entry = { story, imageSrc, fetchedAt };
    entries.set(id, entry);
    if (!open) forget(id);
    return entry;
  };

  const load = (id: string): Promise<LoadedStory> => {
    const loaded = peek(id);
    if (loaded) return Promise.resolve(loaded);

    let request = requests.get(id);
    if (!request) {
      request = fetchStory(id).finally(() => {
        requests.delete(id);
      });
      requests.set(id, request);
    }
    return request;
  };

  return {
    peek,
    load,
    forget,
    preload: (id: string) => {
      load(id)
        .then(({ imageSrc }) => {
          if (imageSrc) new Image().src = imageSrc;
        })
        // It is asked for again, and handled, when its turn comes
        .catch(() => undefined);
    },
    /** For an effect: lets go of the images when the viewer closes */
    hold: () => {
      open = true;
      return () => {
        open = false;
        Array.from(entries.keys()).forEach(forget);
      };
    },
  };
};

export type StoryLoader = ReturnType<typeof createStoryLoader>;
