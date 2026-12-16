import {
  createPlaylist,
  currentStoryId,
  firstStoryId,
  playlistReducer,
  upcomingStoryId,
} from './playlist';
import type { PlaylistAction } from './playlist';
import { makeGroup, makeTray } from './test_helpers';

const tray = makeTray({
  own: {
    stories: [
      { id: 'o1', created_at: '2026-12-16T10:00:00Z', under_review: false },
    ],
  },
  following: [
    makeGroup('ann', { a1: true, a2: false, a3: false }),
    makeGroup('bea', { b1: true, b2: true }),
  ],
  discover: [makeGroup('cat', { c1: false })],
});

const play = (id: string, ...actions: PlaylistAction['type'][]) => {
  const playlist = actions.reduce(
    (state, type) => playlistReducer(state, { type } as PlaylistAction),
    createPlaylist(tray, id),
  );
  return playlist.finished ? 'finished' : currentStoryId(playlist);
};

describe('story playlist', () => {
  it('opens an author at the first unseen story, or the first one', () => {
    expect(tray.following.map(firstStoryId)).toEqual(['a2', 'b1']);
  });

  it('plays through the authors in the order of the tray', () => {
    expect(play('a2', 'next')).toBe('a3');
    expect(play('a2', 'next', 'next')).toBe('b1');
    expect(play('b2', 'next')).toBe('c1');
    expect(play('c1', 'next')).toBe('finished');
  });

  it('goes back, and stays on the very first story', () => {
    expect(play('a3', 'previous')).toBe('a2');
    expect(play('b1', 'previous')).toBe('a2');
    expect(play('a1', 'previous')).toBe('a1');
    expect(play('a3', 'nextAuthor')).toBe('b1');
    expect(play('c1', 'previousAuthor')).toBe('b1');
  });

  it('keeps own stories, and stories outside the tray, to themselves', () => {
    expect(play('o1', 'next')).toBe('finished');
    expect(play('x1')).toBe('x1');
    expect(play('x1', 'next')).toBe('finished');
    expect(createPlaylist(null, 'x1').authors).toHaveLength(1);
  });

  it('moves on when the current story is gone', () => {
    const remove = (id: string, gone: string) => {
      const state = playlistReducer(createPlaylist(tray, id), {
        type: 'remove',
        id: gone,
      });
      return state.finished ? 'finished' : currentStoryId(state);
    };

    expect(remove('a2', 'a2')).toBe('a3');
    expect(remove('a3', 'a3')).toBe('b1');
    expect(remove('a3', 'a1')).toBe('a3');
    expect(remove('b1', 'c1')).toBe('b1');
    expect(remove('c1', 'c1')).toBe('finished');
    expect(remove('o1', 'o1')).toBe('finished');
  });

  it('knows what to preload', () => {
    expect(upcomingStoryId(createPlaylist(tray, 'a3'))).toBe('b1');
    expect(upcomingStoryId(createPlaylist(tray, 'c1'))).toBeUndefined();
  });
});
