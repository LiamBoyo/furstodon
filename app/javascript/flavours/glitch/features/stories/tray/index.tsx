// Furstodon: the row of stories on top of the home timeline. Shows the
// server's sections in the server's order and never sorts anything itself.

import { useCallback, useEffect } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import classNames from 'classnames';
import { Link } from 'react-router-dom';

import { PlusIcon } from '@phosphor-icons/react';

import type { ApiStoryTrayGroupJSON } from 'flavours/glitch/api_types/stories';
import { Avatar } from 'flavours/glitch/components/avatar';
import { useAppHistory } from 'flavours/glitch/components/router';
import { useAccount } from 'flavours/glitch/hooks/useAccount';
import { useIsDocumentVisible } from 'flavours/glitch/hooks/useIsDocumentVisible';
import { furstodonStoriesEnabled, me } from 'flavours/glitch/initial_state';

import { firstStoryId } from '../playlist';
import { loadStoryTray, useStoryTray } from '../tray_store';

import { rememberOpenedStory, takeReturnedFocus } from './focus';
import classes from './styles.module.scss';

const AVATAR_SIZE = 56;

const messages = defineMessages({
  title: { id: 'furstodon.stories.title', defaultMessage: 'Stories' },
  discover: { id: 'furstodon.stories.discover', defaultMessage: 'Discover' },
  openUnseen: {
    id: 'furstodon.stories.open_unseen',
    defaultMessage: 'Story by {name}, {count} unseen',
  },
  openSeen: {
    id: 'furstodon.stories.open_seen',
    defaultMessage: 'Story by {name}, seen',
  },
  openTagged: {
    id: 'furstodon.stories.open_tagged',
    defaultMessage: '{label}, you are tagged',
  },
  openOwn: {
    id: 'furstodon.stories.open_own',
    defaultMessage: 'Open your story',
  },
  create: { id: 'furstodon.stories.create', defaultMessage: 'New story' },
});

const useOpenStory = () => {
  const history = useAppHistory();

  return useCallback(
    (key: string, id: string) => {
      rememberOpenedStory(key);
      // The viewer takes the focus itself
      history.push(`/stories/${id}`, { focusTarget: false });
    },
    [history],
  );
};

const TrayGroup: React.FC<{ group: ApiStoryTrayGroupJSON }> = ({ group }) => {
  const intl = useIntl();
  const openStory = useOpenStory();
  const { account, unseen_count: unseenCount, tagged } = group;
  const name = account.display_name || account.username;

  const handleClick = useCallback(() => {
    const id = firstStoryId(group);
    if (id) openStory(group.account.id, id);
  }, [group, openStory]);

  const label = unseenCount
    ? intl.formatMessage(messages.openUnseen, { name, count: unseenCount })
    : intl.formatMessage(messages.openSeen, { name });

  return (
    <li className={classes.item}>
      <button
        type='button'
        className={classes.button}
        data-story-author={account.id}
        aria-label={
          tagged ? intl.formatMessage(messages.openTagged, { label }) : label
        }
        onClick={handleClick}
      >
        <span
          className={classNames(
            classes.ring,
            unseenCount > 0 && classes.unseen,
          )}
        >
          <Avatar account={account} size={AVATAR_SIZE} />
          {tagged && <span className={classes.tagged}>@</span>}
        </span>
        <span className={classes.name}>{name}</span>
      </button>
    </li>
  );
};

const OwnItem: React.FC<{ firstId?: string; canPost: boolean }> = ({
  firstId,
  canPost,
}) => {
  const intl = useIntl();
  const account = useAccount(me);
  const openStory = useOpenStory();

  const handleClick = useCallback(() => {
    if (firstId) openStory('own', firstId);
  }, [firstId, openStory]);

  if (!firstId && !canPost) return null;

  const content = (
    <>
      <span className={classNames(classes.ring, !firstId && classes.empty)}>
        <Avatar account={account} size={AVATAR_SIZE} />
        {!firstId && (
          <span className={classes.add}>
            <PlusIcon aria-hidden />
          </span>
        )}
      </span>
      <span className={classes.name}>
        <FormattedMessage id='furstodon.stories.you' defaultMessage='You' />
      </span>
    </>
  );

  return (
    <li className={classes.item}>
      {firstId ? (
        <button
          type='button'
          className={classes.button}
          data-story-author='own'
          aria-label={intl.formatMessage(messages.openOwn)}
          onClick={handleClick}
        >
          {content}
        </button>
      ) : (
        <Link
          to='/stories/new'
          className={classes.button}
          aria-label={intl.formatMessage(messages.create)}
        >
          {content}
        </Link>
      )}
      {firstId && canPost && (
        <Link
          to='/stories/new'
          className={classes.add}
          aria-label={intl.formatMessage(messages.create)}
          title={intl.formatMessage(messages.create)}
        >
          <PlusIcon aria-hidden />
        </Link>
      )}
    </li>
  );
};

/** Left and right move between the avatars */
const handleKeyDown = (e: React.KeyboardEvent<HTMLElement>) => {
  if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;

  const items = Array.from(
    e.currentTarget.querySelectorAll<HTMLElement>('button, a'),
  );
  const index = items.findIndex((item) => item === document.activeElement);
  const forward =
    (e.key === 'ArrowRight') !==
    (getComputedStyle(e.currentTarget).direction === 'rtl');
  const target = index === -1 ? null : items[index + (forward ? 1 : -1)];

  if (target) {
    e.preventDefault();
    target.focus();
  }
};

const Tray: React.FC = () => {
  const intl = useIntl();
  const tray = useStoryTray();
  const isVisible = useIsDocumentVisible();

  useEffect(() => {
    if (isVisible) void loadStoryTray();
  }, [isVisible]);

  useEffect(() => {
    takeReturnedFocus();
  }, []);

  if (!tray) return null;

  const { own, following, discover } = tray;
  const hasOwn = own.can_post || own.stories.length > 0;

  if (!hasOwn && following.length === 0 && discover.length === 0) return null;

  return (
    // The arrow keys only add to the buttons inside
    // eslint-disable-next-line jsx-a11y/no-noninteractive-element-interactions
    <section
      className={classes.tray}
      aria-label={intl.formatMessage(messages.title)}
      onKeyDown={handleKeyDown}
    >
      {(hasOwn || following.length > 0) && (
        // Without list bullets, Safari needs the role
        // eslint-disable-next-line jsx-a11y/no-redundant-roles
        <ul role='list' className={classes.list}>
          <OwnItem firstId={own.stories[0]?.id} canPost={own.can_post} />
          {following.map((group) => (
            <TrayGroup key={group.account.id} group={group} />
          ))}
        </ul>
      )}
      {discover.length > 0 && (
        <div className={classes.discover}>
          <h2 className={classes.discoverTitle}>
            {intl.formatMessage(messages.discover)}
          </h2>
          {/* eslint-disable-next-line jsx-a11y/no-redundant-roles */}
          <ul
            role='list'
            className={classes.list}
            aria-label={intl.formatMessage(messages.discover)}
          >
            {discover.map((group) => (
              <TrayGroup key={group.account.id} group={group} />
            ))}
          </ul>
        </div>
      )}
    </section>
  );
};

export const StoriesTray: React.FC = () =>
  furstodonStoriesEnabled ? <Tray /> : null;
