// Furstodon: a block of upcoming events between the posts of the home
// timeline (see ./insert.ts): a horizontally scrolling row of up to six event
// cards (see ./event_feed_card.tsx) and a "More events" link. Events with
// followed participants come first (/api/v1/local_events?scope=feed).
//
// The block keeps one fixed height whether loading or loaded, and the events
// are fetched once per page load, so it never shifts the posts around it or
// a restored scroll position.

import {
  useCallback,
  useEffect,
  useId,
  useState,
  useSyncExternalStore,
} from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import { CalendarDotsIcon, XIcon } from '@phosphor-icons/react';

import { apiGetLocalEvents } from 'flavours/glitch/api/local_events';
import type { ApiLocalEventJSON } from 'flavours/glitch/api_types/local_events';

import { EventFeedCard } from './event_feed_card';
import {
  dismissFeedBlock,
  isFeedBlockAllowed,
  markFeedBlockShown,
} from './visibility';

export const FEED_BLOCK_EVENTS_LIMIT = 6;

const messages = defineMessages({
  dismiss: {
    id: 'events_feed_block.dismiss',
    defaultMessage: 'Hide events for today',
  },
});

type FeedState =
  | { status: 'idle' }
  | { status: 'loading' }
  | { status: 'loaded'; events: ApiLocalEventJSON[] }
  | { status: 'empty' };

let feedState: FeedState = { status: 'idle' };
const listeners = new Set<() => void>();

const setFeedState = (state: FeedState) => {
  feedState = state;
  listeners.forEach((listener) => {
    listener();
  });
};

const subscribe = (listener: () => void) => {
  listeners.add(listener);
  return () => listeners.delete(listener);
};

const getSnapshot = () => feedState;

/** Fetches the events once per page load; errors leave the block out */
export const loadFeedBlockEvents = () => {
  if (feedState.status !== 'idle') return;

  setFeedState({ status: 'loading' });

  apiGetLocalEvents({ scope: 'feed', limit: FEED_BLOCK_EVENTS_LIMIT })
    .then((events) => {
      if (events.length === 0) {
        setFeedState({ status: 'empty' });
      } else {
        setFeedState({
          status: 'loaded',
          events: events.slice(0, FEED_BLOCK_EVENTS_LIMIT),
        });
        markFeedBlockShown();
      }
    })
    .catch(() => {
      setFeedState({ status: 'empty' });
    });
};

/** Whether the block turned out to have nothing to show */
export const isFeedBlockEmpty = () => feedState.status === 'empty';

/** Only for tests */
export const resetFeedBlockEvents = () => {
  feedState = { status: 'idle' };
};

/** The last card of the row: to the events page, as big as the others */
const MoreEventsCard: React.FC = () => (
  <li className='events-feed-block__item'>
    <Link to='/events' className='events-feed-card events-feed-card--more'>
      <CalendarDotsIcon aria-hidden className='events-feed-card__more-icon' />
      <span className='events-feed-card__more-label'>
        <FormattedMessage
          id='events_feed_block.more'
          defaultMessage='More events'
        />
      </span>
    </Link>
  </li>
);

/** Cards shown while loading, so the row is not empty */
const PLACEHOLDER_CARDS = 3;

export const EventsFeedBlock: React.FC = () => {
  const intl = useIntl();
  const headingId = useId();
  const state = useSyncExternalStore(subscribe, getSnapshot);
  const [dismissed, setDismissed] = useState(false);

  useEffect(() => {
    loadFeedBlockEvents();
  }, []);

  const handleDismiss = useCallback(() => {
    dismissFeedBlock();
    setDismissed(true);
  }, []);

  // Nothing at all, so the article around it is :empty and j/k skips it
  if (dismissed || !isFeedBlockAllowed() || state.status === 'empty') {
    return null;
  }

  const loading = state.status !== 'loaded';

  return (
    <div
      className='events-feed-block focusable'
      tabIndex={-1}
      role='region'
      aria-labelledby={headingId}
      aria-busy={loading}
    >
      <div className='events-feed-block__header'>
        <h2 id={headingId} className='events-feed-block__title'>
          <FormattedMessage
            id='events_feed_block.title'
            defaultMessage='Upcoming events'
          />
        </h2>
        <div className='events-feed-block__actions'>
          <Link to='/events' className='events-feed-block__all'>
            <FormattedMessage id='events_feed_block.all' defaultMessage='All' />
          </Link>
          <button
            type='button'
            className='events-feed-block__dismiss'
            aria-label={intl.formatMessage(messages.dismiss)}
            title={intl.formatMessage(messages.dismiss)}
            onClick={handleDismiss}
          >
            <XIcon aria-hidden />
          </button>
        </div>
      </div>

      {loading ? (
        <div className='events-feed-block__scroller' aria-hidden>
          {Array.from({ length: PLACEHOLDER_CARDS }, (_, i) => (
            <div key={i} className='events-feed-block__item'>
              <div className='events-feed-card events-feed-card--placeholder' />
            </div>
          ))}
        </div>
      ) : (
        <ul className='events-feed-block__scroller' aria-labelledby={headingId}>
          {state.events.map((event) => (
            <EventFeedCard key={event.id} event={event} coverUrl={null} />
          ))}
          <MoreEventsCard />
        </ul>
      )}
    </div>
  );
};
