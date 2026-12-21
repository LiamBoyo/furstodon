// Furstodon: "Upcoming events" card in the empty right-hand column of the
// single-column layout. Shows the next public events with their dates and
// how many people are interested (interested + going), and which followed
// accounts take part.

import { useEffect, useId, useState } from 'react';

import { FormattedMessage, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import { apiGetLocalEvents } from 'flavours/glitch/api/local_events';
import type { ApiLocalEventJSON } from 'flavours/glitch/api_types/local_events';

import { eventPath, formatEventStart } from '../utils';

import { FollowedAttending } from './followed_attending';

export const UPCOMING_EVENTS_LIMIT = 5;

type State =
  | { status: 'loading' }
  | { status: 'error' }
  | { status: 'loaded'; events: ApiLocalEventJSON[] };

export const UpcomingEventsCard: React.FC = () => {
  const intl = useIntl();
  const headingId = useId();
  const [state, setState] = useState<State>({ status: 'loading' });

  useEffect(() => {
    const controller = new AbortController();

    apiGetLocalEvents(
      { scope: 'upcoming', limit: UPCOMING_EVENTS_LIMIT },
      controller.signal,
    )
      .then((events) => {
        setState({ status: 'loaded', events });
      })
      .catch(() => {
        if (!controller.signal.aborted) setState({ status: 'error' });
      });

    return () => {
      controller.abort();
    };
  }, []);

  // A failing sidebar card should not get in the way: just leave it out
  if (state.status === 'error') return null;

  return (
    <section className='upcoming-events-card' aria-labelledby={headingId}>
      <h2 id={headingId} className='upcoming-events-card__title'>
        <FormattedMessage
          id='upcoming_events.title'
          defaultMessage='Upcoming events'
        />
      </h2>

      {state.status === 'loading' && (
        <p className='upcoming-events-card__empty' aria-busy>
          <FormattedMessage
            id='upcoming_events.loading'
            defaultMessage='Loading…'
          />
        </p>
      )}

      {state.status === 'loaded' && state.events.length === 0 && (
        <p className='upcoming-events-card__empty'>
          <FormattedMessage
            id='upcoming_events.empty'
            defaultMessage='No upcoming events.'
          />
        </p>
      )}

      {state.status === 'loaded' && state.events.length > 0 && (
        <ul className='upcoming-events-card__list'>
          {state.events.slice(0, UPCOMING_EVENTS_LIMIT).map((event) => (
            <li key={event.id} className='upcoming-events-card__item'>
              <Link
                to={eventPath(event.slug)}
                className='upcoming-events-card__name'
              >
                {event.title}
              </Link>
              <span className='upcoming-events-card__meta'>
                <time dateTime={event.starts_at}>
                  {formatEventStart(intl, event.starts_at)}
                </time>
                {' · '}
                <FormattedMessage
                  id='upcoming_events.interested'
                  defaultMessage='{count, plural, one {# interested} other {# interested}}'
                  values={{ count: event.participants_count }}
                />
              </span>
              {event.followed_attending && (
                <span className='upcoming-events-card__followed'>
                  <FollowedAttending summary={event.followed_attending} />
                </span>
              )}
            </li>
          ))}
        </ul>
      )}

      <Link to='/events' className='upcoming-events-card__all'>
        <FormattedMessage
          id='upcoming_events.all'
          defaultMessage='All events'
        />
      </Link>
    </section>
  );
};
