// Furstodon: which story the viewer shows next. Authors play in the order of
// the tray, each one's stories oldest first, from the first unseen one.

import type {
  ApiStoryTrayGroupJSON,
  ApiStoryTrayJSON,
} from 'flavours/glitch/api_types/stories';

interface PlaylistAuthor {
  key: string;
  storyIds: string[];
  start: number;
}

export interface Playlist {
  authors: PlaylistAuthor[];
  author: number;
  story: number;
  finished: boolean;
}

export type PlaylistAction =
  | { type: 'next' | 'previous' | 'nextAuthor' | 'previousAuthor' }
  | { type: 'remove'; id: string };

const firstUnseen = ({ stories }: ApiStoryTrayGroupJSON) =>
  Math.max(
    stories.findIndex(({ seen }) => !seen),
    0,
  );

/** The story to open when an author is picked in the tray */
export const firstStoryId = (group: ApiStoryTrayGroupJSON) =>
  group.stories[firstUnseen(group)]?.id;

/** A story outside the tray plays alone; own stories never lead to others */
export const createPlaylist = (
  tray: ApiStoryTrayJSON | null,
  id: string,
): Playlist => {
  const own = tray?.own.stories.map((story) => story.id) ?? [];
  if (own.includes(id)) {
    return {
      authors: [{ key: 'own', storyIds: own, start: 0 }],
      author: 0,
      story: own.indexOf(id),
      finished: false,
    };
  }

  const authors = [...(tray?.following ?? []), ...(tray?.discover ?? [])].map(
    (group) => ({
      key: group.account.id,
      storyIds: group.stories.map((story) => story.id),
      start: firstUnseen(group),
    }),
  );
  const author = authors.findIndex(({ storyIds }) => storyIds.includes(id));
  const story = authors[author]?.storyIds.indexOf(id);

  if (story === undefined) {
    return {
      authors: [{ key: id, storyIds: [id], start: 0 }],
      author: 0,
      story: 0,
      finished: false,
    };
  }

  return { authors, author, story, finished: false };
};

const goToAuthor = (playlist: Playlist, author: number): Playlist => {
  const target = playlist.authors[author];
  if (!target) return playlist;

  return { ...playlist, author, story: target.start };
};

const removeStory = (playlist: Playlist, id: string): Playlist => {
  const author = playlist.authors.findIndex(({ storyIds }) =>
    storyIds.includes(id),
  );
  const target = playlist.authors[author];
  if (!target) return playlist;

  const index = target.storyIds.indexOf(id);
  const storyIds = target.storyIds.filter((storyId) => storyId !== id);
  const isCurrentAuthor = author === playlist.author;

  if (storyIds.length === 0) {
    const authors = playlist.authors.filter((_, i) => i !== author);
    const next = playlist.author - (author < playlist.author ? 1 : 0);
    const nextAuthor = authors[next];

    if (!nextAuthor) return { ...playlist, finished: true };

    return {
      ...playlist,
      authors,
      author: next,
      story: isCurrentAuthor ? nextAuthor.start : playlist.story,
    };
  }

  const authors = playlist.authors.map((item, i) =>
    i === author
      ? {
          ...item,
          storyIds,
          start: Math.min(
            item.start - (index < item.start ? 1 : 0),
            storyIds.length - 1,
          ),
        }
      : item,
  );

  if (!isCurrentAuthor) return { ...playlist, authors };

  const story = playlist.story - (index < playlist.story ? 1 : 0);
  if (story < storyIds.length) return { ...playlist, authors, story };

  // It was the author's last one
  return author + 1 < authors.length
    ? goToAuthor({ ...playlist, authors }, author + 1)
    : { ...playlist, finished: true };
};

export const playlistReducer = (
  playlist: Playlist,
  action: PlaylistAction,
): Playlist => {
  const current = playlist.authors[playlist.author];
  if (!current || playlist.finished) return playlist;

  const nextAuthor = () =>
    playlist.author + 1 < playlist.authors.length
      ? goToAuthor(playlist, playlist.author + 1)
      : { ...playlist, finished: true };

  switch (action.type) {
    case 'next':
      return playlist.story + 1 < current.storyIds.length
        ? { ...playlist, story: playlist.story + 1 }
        : nextAuthor();
    case 'previous':
      return playlist.story > 0
        ? { ...playlist, story: playlist.story - 1 }
        : goToAuthor(playlist, playlist.author - 1);
    case 'nextAuthor':
      return nextAuthor();
    case 'previousAuthor':
      return goToAuthor(playlist, playlist.author - 1);
    case 'remove':
      return removeStory(playlist, action.id);
  }
};

export const currentStoryId = (playlist: Playlist) =>
  playlist.authors[playlist.author]?.storyIds[playlist.story];

/** The story to preload */
export const upcomingStoryId = (playlist: Playlist) => {
  const next = playlistReducer(playlist, { type: 'next' });
  return next.finished ? undefined : currentStoryId(next);
};
