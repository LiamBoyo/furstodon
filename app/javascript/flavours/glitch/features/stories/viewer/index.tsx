// Furstodon: /stories/:id, the full screen stories viewer. It has an address
// so that "back" closes it and stories can be linked to.

import { useCallback, useEffect, useReducer, useRef, useState } from 'react';
import { createPortal } from 'react-dom';

import { defineMessages, useIntl } from 'react-intl';

import { useLocation, useParams } from 'react-router';

import {
  CaretLeftIcon,
  CaretRightIcon,
  PauseIcon,
  PlayIcon,
  XIcon,
} from '@phosphor-icons/react';
import { Helmet } from '@unhead/react/helmet';

import { IconButton } from 'flavours/glitch/components/button';
import { LoadingIndicator } from 'flavours/glitch/components/loading_indicator';
import { useAppHistory } from 'flavours/glitch/components/router';
import type { LocationState } from 'flavours/glitch/components/router';
import { useBodyScrollLock } from 'flavours/glitch/hooks/useBodyScrollLock';
import { useIsDocumentVisible } from 'flavours/glitch/hooks/useIsDocumentVisible';

import {
  createPlaylist,
  currentStoryId,
  playlistReducer,
  upcomingStoryId,
} from '../playlist';
import { returnFocusToTray } from '../tray/focus';
import {
  getStoryTray,
  loadStoryTray,
  removeStoryFromTray,
} from '../tray_store';

import { trapFocus } from './focus_trap';
import type { Gesture } from './gestures';
import { createStoryLoader } from './loader';
import { Story } from './story';
import classes from './styles.module.scss';

const messages = defineMessages({
  title: { id: 'furstodon.stories.title', defaultMessage: 'Stories' },
  by: {
    id: 'furstodon.stories.by',
    defaultMessage: 'Story by {name}',
  },
  close: { id: 'lightbox.close', defaultMessage: 'Close' },
  next: { id: 'lightbox.next', defaultMessage: 'Next' },
  previous: { id: 'lightbox.previous', defaultMessage: 'Previous' },
  pause: { id: 'video.pause', defaultMessage: 'Pause' },
  play: { id: 'video.play', defaultMessage: 'Play' },
});

const Player: React.FC<{
  initialId: string;
  onClose: () => void;
  onAuthor: (name: string) => void;
}> = ({ initialId, onClose, onAuthor }) => {
  const intl = useIntl();
  const isVisible = useIsDocumentVisible();
  const [playlist, dispatch] = useReducer(playlistReducer, null, () =>
    createPlaylist(getStoryTray(), initialId),
  );
  const [loader] = useState(createStoryLoader);
  const [paused, setPaused] = useState(false);
  const frameRef = useRef<HTMLDivElement>(null);

  const id = currentStoryId(playlist);
  const nextId = upcomingStoryId(playlist);
  const { finished } = playlist;
  const author = playlist.authors[playlist.author];

  useEffect(() => loader.hold(), [loader]);

  useEffect(() => {
    if (finished) onClose();
  }, [finished, onClose]);

  // The current story goes first, then the one after it
  useEffect(() => {
    if (!id || !nextId) return;
    loader
      .load(id)
      .catch(() => undefined)
      .finally(() => {
        loader.preload(nextId);
      });
  }, [id, nextId, loader]);

  // A button of the previous story may have had the focus
  useEffect(() => {
    if (!frameRef.current?.parentElement?.contains(document.activeElement)) {
      frameRef.current?.focus();
    }
  }, [id]);

  const go = useCallback(
    (type: 'next' | 'previous' | 'nextAuthor' | 'previousAuthor') => {
      setPaused(false);
      dispatch({ type });
    },
    [],
  );

  const handleNext = useCallback(() => {
    go('next');
  }, [go]);
  const handlePrevious = useCallback(() => {
    go('previous');
  }, [go]);
  const handlePause = useCallback(() => {
    setPaused((value) => !value);
  }, []);

  // 404: expired, deleted or frozen meanwhile. Move on without a word
  const handleGone = useCallback((goneId: string) => {
    removeStoryFromTray(goneId);
    dispatch({ type: 'remove', id: goneId });
  }, []);

  const handleGesture = useCallback(
    (gesture: Exclude<Gesture, 'up'>) => {
      if (gesture === 'close') {
        onClose();
      } else {
        go(gesture);
      }
    },
    [go, onClose],
  );

  const handleKeyDown = useCallback(
    (e: React.KeyboardEvent<HTMLDivElement>) => {
      // Keep the web UI's hotkeys out
      e.stopPropagation();

      switch (e.key) {
        case 'Escape':
          onClose();
          break;
        case 'ArrowLeft':
          go('previous');
          break;
        case 'ArrowRight':
          go('next');
          break;
        case ' ':
          // Space presses the focused button, if there is one
          if (e.target instanceof Element && e.target.closest('button, a')) {
            return;
          }
          handlePause();
          break;
        default:
          trapFocus(e);
          return;
      }
      e.preventDefault();
    },
    [go, handlePause, onClose],
  );

  return (
    // eslint-disable-next-line jsx-a11y/no-static-element-interactions
    <div className={classes.player} onKeyDown={handleKeyDown}>
      <IconButton
        className={classes.side}
        variant='ghost'
        color='media'
        icon={CaretLeftIcon}
        onClick={handlePrevious}
      >
        {intl.formatMessage(messages.previous)}
      </IconButton>

      <div ref={frameRef} className={classes.frame} tabIndex={-1}>
        {id && author && !finished && (
          <Story
            key={id}
            id={id}
            index={playlist.story}
            count={author.storyIds.length}
            loader={loader}
            paused={paused || !isVisible}
            onNext={handleNext}
            onGone={handleGone}
            onGesture={handleGesture}
            onAuthor={onAuthor}
          />
        )}
      </div>

      <IconButton
        className={classes.side}
        variant='ghost'
        color='media'
        icon={CaretRightIcon}
        onClick={handleNext}
      >
        {intl.formatMessage(messages.next)}
      </IconButton>

      <div className={classes.controls}>
        <IconButton
          size='sm'
          variant='ghost'
          color='media'
          icon={paused ? PlayIcon : PauseIcon}
          onClick={handlePause}
        >
          {intl.formatMessage(paused ? messages.play : messages.pause)}
        </IconButton>
        <IconButton
          size='sm'
          variant='ghost'
          color='media'
          icon={XIcon}
          onClick={onClose}
        >
          {intl.formatMessage(messages.close)}
        </IconButton>
      </div>
    </div>
  );
};

export const StoryViewer: React.FC = () => {
  const intl = useIntl();
  const history = useAppHistory();
  const location = useLocation<LocationState>();
  const { id } = useParams<{ id: string }>();
  const [ready, setReady] = useState(() => getStoryTray() !== null);
  const [name, setName] = useState('');
  const closedRef = useRef(false);

  useBodyScrollLock();

  // Opened from a link: what plays next still comes from the tray
  useEffect(() => {
    if (ready) return undefined;
    let ignore = false;

    void loadStoryTray().then(() => {
      if (!ignore) setReady(true);
    });

    return () => {
      ignore = true;
    };
  }, [ready]);

  useEffect(() => returnFocusToTray, []);

  const fromMastodon = !!location.state?.fromMastodon;
  const handleClose = useCallback(() => {
    if (closedRef.current) return;
    closedRef.current = true;

    if (fromMastodon) {
      history.goBack();
    } else {
      history.replace('/home');
    }
  }, [history, fromMastodon]);

  const title = name
    ? intl.formatMessage(messages.by, { name })
    : intl.formatMessage(messages.title);

  return createPortal(
    <div
      className={classes.viewer}
      role='dialog'
      aria-modal='true'
      // On black whatever the theme is
      data-color-scheme='dark'
      aria-label={title}
    >
      {ready ? (
        <Player
          key={id}
          initialId={id}
          onClose={handleClose}
          onAuthor={setName}
        />
      ) : (
        <LoadingIndicator />
      )}
      <Helmet>
        <title>{title}</title>
        <meta name='robots' content='noindex' />
      </Helmet>
    </div>,
    document.body,
  );
};

// eslint-disable-next-line import/no-default-export
export default StoryViewer;
