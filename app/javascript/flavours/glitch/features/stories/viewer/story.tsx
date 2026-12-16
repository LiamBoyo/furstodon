// Furstodon: one story in the viewer: loads it, plays it for a few seconds,
// records the view and offers what can be done with it.

import { useCallback, useEffect, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import classNames from 'classnames';
import { Link } from 'react-router-dom';

import { DotsThreeIcon, EyeIcon } from '@phosphor-icons/react';

import {
  apiDeleteStory,
  apiRemoveOwnStoryTag,
  apiViewStory,
} from 'flavours/glitch/api/stories';
import { Avatar } from 'flavours/glitch/components/avatar';
import { Button, IconButton } from 'flavours/glitch/components/button';
import { LoadingIndicator } from 'flavours/glitch/components/loading_indicator';
import { RelativeTimestamp } from 'flavours/glitch/components/relative_timestamp';
import { useStorageState } from 'flavours/glitch/hooks/useStorage';

import { StoryCanvas } from '../canvas';
import { markStorySeen, removeStoryFromTray } from '../tray_store';

import { useStoryGestures } from './gestures';
import type { Gesture } from './gestures';
import { isGone } from './loader';
import type { LoadedStory, StoryLoader } from './loader';
import { ReportSheet } from './report_sheet';
import { StorySheet } from './sheet';
import classes from './styles.module.scss';
import { useCountdown } from './use_countdown';
import { ViewersSheet } from './viewers_sheet';

export const STORY_DURATION = 6000;
/** A story counts as seen after being on screen this long */
export const VIEW_DELAY = 1000;

const messages = defineMessages({
  menu: { id: 'furstodon.stories.menu', defaultMessage: 'Story options' },
  viewers: {
    id: 'furstodon.stories.viewers_count',
    defaultMessage: 'Seen by {count}',
  },
});

type Sheet = 'menu' | 'report' | 'delete' | 'viewers';

export const Story: React.FC<{
  id: string;
  index: number;
  count: number;
  loader: StoryLoader;
  paused: boolean;
  onNext: () => void;
  onGone: (id: string) => void;
  onGesture: (gesture: Exclude<Gesture, 'up'>) => void;
  onAuthor: (name: string) => void;
}> = ({
  id,
  index,
  count,
  loader,
  paused,
  onNext,
  onGone,
  onGesture,
  onAuthor,
}) => {
  const intl = useIntl();
  const [loaded, setLoaded] = useState<LoadedStory | undefined>(() =>
    loader.peek(id),
  );
  const [attempt, setAttempt] = useState(0);
  const [failed, setFailed] = useState(false);
  const [imageReady, setImageReady] = useState(false);
  const [holding, setHolding] = useState(false);
  const [sheet, setSheet] = useState<Sheet | null>(null);
  const [busy, setBusy] = useState(false);
  const [actionFailed, setActionFailed] = useState(false);
  const [untagged, setUntagged] = useState(false);
  const [noticeSeen, setNoticeSeen] = useStorageState<boolean>(
    'furstodon-stories-notice',
    false,
  );

  const story = loaded?.story;
  const name = story
    ? story.account.display_name || story.account.username
    : '';

  useEffect(() => {
    let ignore = false;

    loader
      .load(id)
      .then((result) => {
        if (ignore) return;
        setLoaded(result);
        setFailed(false);
      })
      .catch((error: unknown) => {
        if (ignore) return;
        if (isGone(error)) {
          onGone(id);
        } else {
          setFailed(true);
        }
      });

    return () => {
      ignore = true;
    };
  }, [id, attempt, loader, onGone]);

  useEffect(() => {
    if (name) onAuthor(name);
  }, [name, onAuthor]);

  const retry = useCallback(() => {
    loader.forget(id);
    setLoaded(undefined);
    setFailed(false);
    setImageReady(false);
    setAttempt((value) => value + 1);
  }, [id, loader]);

  const handleImageLoad = useCallback(() => {
    setImageReady(true);
  }, []);

  // The address may have expired on the way: one new try, then move on
  const handleImageError = useCallback(() => {
    if (attempt === 0) {
      retry();
    } else {
      onNext();
    }
  }, [attempt, retry, onNext]);

  const visible = !!story && (story.kind === 'text' || imageReady);
  const showNotice = visible && !story.own && !noticeSeen;
  const running =
    visible && !paused && !holding && sheet === null && !showNotice;

  useCountdown(STORY_DURATION, running, onNext);

  const handleViewed = useCallback(() => {
    // The server ignores the author too, but there is no need to ask
    if (!story || story.own) return;
    markStorySeen(id);
    if (!story.seen) apiViewStory(id).catch(() => undefined);
  }, [id, story]);

  useCountdown(VIEW_DELAY, running, handleViewed);

  const isOwn = !!story?.own;
  const handleGesture = useCallback(
    (gesture: Gesture) => {
      if (gesture !== 'up') {
        onGesture(gesture);
      } else if (isOwn) {
        setSheet('viewers');
      }
    },
    [isOwn, onGesture],
  );
  const gestures = useStoryGestures({
    onGesture: handleGesture,
    onHold: setHolding,
  });

  const closeSheet = useCallback(() => {
    setSheet(null);
    setActionFailed(false);
  }, []);
  const openMenu = useCallback(() => {
    setSheet('menu');
  }, []);
  const openReport = useCallback(() => {
    setSheet('report');
  }, []);
  const openDelete = useCallback(() => {
    setSheet('delete');
  }, []);
  const openViewers = useCallback(() => {
    setSheet('viewers');
  }, []);
  const acceptNotice = useCallback(() => {
    setNoticeSeen(true);
  }, [setNoticeSeen]);

  const handleDelete = useCallback(() => {
    setBusy(true);
    setActionFailed(false);
    apiDeleteStory(id)
      .then(() => {
        removeStoryFromTray(id);
        onGone(id);
      })
      .catch(() => {
        setBusy(false);
        setActionFailed(true);
      });
  }, [id, onGone]);

  const handleUntag = useCallback(() => {
    setBusy(true);
    setActionFailed(false);
    apiRemoveOwnStoryTag(id)
      .then(() => {
        loader.forget(id);
        setUntagged(true);
        setSheet(null);
      })
      .catch(() => {
        setActionFailed(true);
      })
      .finally(() => {
        setBusy(false);
      });
  }, [id, loader]);

  const actionError = actionFailed && (
    <p className={classes.sheetError} role='alert'>
      <FormattedMessage
        id='furstodon.stories.error'
        defaultMessage='Something went wrong. Please try again.'
      />
    </p>
  );

  return (
    <>
      {story && (
        <StoryCanvas
          story={story}
          imageSrc={loaded.imageSrc}
          onImageLoad={handleImageLoad}
          onImageError={handleImageError}
        />
      )}

      <div
        className={classes.surface}
        data-testid='story-surface'
        {...gestures}
      />

      {!visible && !failed && (
        <div className={classes.status}>
          <LoadingIndicator />
        </div>
      )}
      {failed && (
        <div className={classes.status} role='alert'>
          <p>
            <FormattedMessage
              id='furstodon.stories.error'
              defaultMessage='Something went wrong. Please try again.'
            />
          </p>
          <Button onClick={retry}>
            <FormattedMessage
              id='furstodon.stories.retry'
              defaultMessage='Try again'
            />
          </Button>
        </div>
      )}

      <div className={classNames(classes.top, holding && classes.faded)}>
        <div className={classes.bars} aria-hidden>
          {Array.from({ length: count }, (_, i) => (
            <span key={i} className={classes.bar}>
              <span
                className={classNames(
                  i < index && classes.barDone,
                  i === index && visible && classes.barCurrent,
                )}
                style={
                  i === index
                    ? {
                        animationDuration: `${STORY_DURATION}ms`,
                        animationPlayState: running ? 'running' : 'paused',
                      }
                    : undefined
                }
              />
            </span>
          ))}
        </div>
        {story && (
          <div className={classes.header}>
            <Link to={`/@${story.account.acct}`} className={classes.author}>
              <Avatar account={story.account} size={32} />
              <span className={classes.authorName}>{name}</span>
            </Link>
            <RelativeTimestamp timestamp={story.created_at} />
            <IconButton
              size='sm'
              variant='ghost'
              color='media'
              icon={DotsThreeIcon}
              onClick={openMenu}
            >
              {intl.formatMessage(messages.menu)}
            </IconButton>
          </div>
        )}
        {story?.under_review && (
          <p className={classes.review}>
            <FormattedMessage
              id='furstodon.stories.under_review'
              defaultMessage='Under review: only you can see this story until the moderators have looked at it.'
            />
          </p>
        )}
      </div>

      {story && (
        <div className={classNames(classes.bottom, holding && classes.faded)}>
          {story.tags.length > 0 && (
            <ul className={classes.tags}>
              {story.tags.map((tag) => (
                <li key={tag.id}>
                  <Link to={`/@${tag.acct}`}>@{tag.username}</Link>
                </li>
              ))}
            </ul>
          )}
          {story.own && (
            <button
              type='button'
              className={classes.views}
              aria-label={intl.formatMessage(messages.viewers, {
                count: story.views_count ?? 0,
              })}
              onClick={openViewers}
            >
              <EyeIcon aria-hidden /> {story.views_count ?? 0}
            </button>
          )}
        </div>
      )}

      {showNotice && (
        <StorySheet
          title={
            <FormattedMessage
              id='furstodon.stories.notice.title'
              defaultMessage='Good to know'
            />
          }
          onClose={acceptNotice}
        >
          <p>
            <FormattedMessage
              id='furstodon.stories.notice'
              defaultMessage='Authors can see who has viewed their stories.'
            />
          </p>
          <Button variant='solid' color='accent' onClick={acceptNotice}>
            <FormattedMessage
              id='furstodon.stories.notice.accept'
              defaultMessage='Got it'
            />
          </Button>
        </StorySheet>
      )}

      {sheet === 'menu' && story && (
        <StorySheet
          title={intl.formatMessage(messages.menu)}
          onClose={closeSheet}
        >
          {story.own ? (
            <Button color='destructive' onClick={openDelete}>
              <FormattedMessage
                id='furstodon.stories.delete'
                defaultMessage='Delete story'
              />
            </Button>
          ) : (
            <>
              {story.tagged && !untagged && (
                <Button loading={busy} onClick={handleUntag}>
                  <FormattedMessage
                    id='furstodon.stories.untag'
                    defaultMessage='Remove me from this story'
                  />
                </Button>
              )}
              <Button color='destructive' onClick={openReport}>
                <FormattedMessage
                  id='furstodon.stories.report'
                  defaultMessage='Report story'
                />
              </Button>
            </>
          )}
          {actionError}
        </StorySheet>
      )}

      {sheet === 'delete' && (
        <StorySheet
          title={
            <FormattedMessage
              id='furstodon.stories.delete.title'
              defaultMessage='Delete this story?'
            />
          }
          onClose={closeSheet}
        >
          <p>
            <FormattedMessage
              id='furstodon.stories.delete.text'
              defaultMessage='It disappears for everyone at once and cannot be restored.'
            />
          </p>
          {actionError}
          <Button
            variant='solid'
            color='destructive'
            loading={busy}
            onClick={handleDelete}
          >
            <FormattedMessage
              id='furstodon.stories.delete'
              defaultMessage='Delete story'
            />
          </Button>
          <Button onClick={closeSheet}>
            <FormattedMessage
              id='furstodon.stories.cancel'
              defaultMessage='Cancel'
            />
          </Button>
        </StorySheet>
      )}

      {sheet === 'report' && <ReportSheet id={id} onClose={closeSheet} />}
      {sheet === 'viewers' && <ViewersSheet id={id} onClose={closeSheet} />}
    </>
  );
};
