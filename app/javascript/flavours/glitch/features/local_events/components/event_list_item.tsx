// Furstodon: one event in the /events list

import { FormattedMessage, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import { EyeSlashIcon, LockIcon, MapPinIcon } from '@phosphor-icons/react';

import type { ApiLocalEventJSON } from 'flavours/glitch/api_types/local_events';

import { eventPath, formatEventDates } from '../utils';

import { FollowedAttending } from './followed_attending';

export const EventListItem: React.FC<{ event: ApiLocalEventJSON }> = ({
  event,
}) => {
  const intl = useIntl();

  return (
    <li className='local-events__item'>
      <span className='local-events__item__heading'>
        <Link to={eventPath(event.slug)} className='local-events__item__title'>
          {event.title}
        </Link>
        {event.short_tag && (
          <>
            {' '}
            <span className='local-event__short-tag'>{event.short_tag}</span>
          </>
        )}
      </span>

      <time dateTime={event.starts_at} className='local-events__item__date'>
        {formatEventDates(intl, event)}
      </time>

      {event.location && (
        <span className='local-events__item__meta'>
          <MapPinIcon aria-hidden /> {event.location}
        </span>
      )}

      <span className='local-events__item__meta'>
        <FormattedMessage
          id='local_events.participants_count'
          defaultMessage='{count, plural, one {# interested} other {# interested}}'
          values={{ count: event.participants_count }}
        />
        {event.visibility === 'private' && (
          <span className='local-events__badge'>
            <LockIcon aria-hidden />{' '}
            <FormattedMessage
              id='local_events.private'
              defaultMessage='Private'
            />
          </span>
        )}
        {event.hidden && (
          <span className='local-events__badge local-events__badge--warning'>
            <EyeSlashIcon aria-hidden />{' '}
            <FormattedMessage
              id='local_events.hidden_badge'
              defaultMessage='Hidden by moderators'
            />
          </span>
        )}
      </span>

      {event.followed_attending && (
        <span className='local-events__item__meta'>
          <FollowedAttending summary={event.followed_attending} />
        </span>
      )}
    </li>
  );
};
