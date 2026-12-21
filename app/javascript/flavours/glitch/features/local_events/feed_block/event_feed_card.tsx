// Furstodon: one event card in the home feed events block. A banner over the
// top half fades into the card; a date badge (month and day), the name and a
// meta line (start time · place) sit on it, and a bottom row tells who takes
// part. The card is one link.
//
// The banner shows coverUrl when there is one (event covers are planned, so
// it is always null for now), otherwise one of a few purple and gold
// gradients, picked from the slug so an event always looks the same.

import { FormattedMessage, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import type { ApiLocalEventJSON } from 'flavours/glitch/api_types/local_events';

import { FollowedAttending } from '../components/followed_attending';
import {
  eventPath,
  formatEventStart,
  formatEventTime,
  safeEventUrl,
} from '../utils';

/** Number of banner gradients, see .events-feed-card__banner--N in the styles */
export const BANNER_VARIANTS = 6;

/** Avatars in the bottom row, overlapping */
const AVATARS_LIMIT = 3;

/** Stable gradient index for a slug (FNV-1a), 0 ≤ n < BANNER_VARIANTS */
export const bannerVariant = (slug: string) => {
  let hash = 0x811c9dc5;

  for (let i = 0; i < slug.length; i++) {
    hash ^= slug.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193);
  }

  return (hash >>> 0) % BANNER_VARIANTS;
};

const Banner: React.FC<{ slug: string; coverUrl: string | null }> = ({
  slug,
  coverUrl,
}) => {
  const src = safeEventUrl(coverUrl);

  if (src) {
    return (
      <span className='events-feed-card__banner events-feed-card__banner--cover'>
        <img src={src} alt='' loading='lazy' decoding='async' />
      </span>
    );
  }

  return (
    <span
      className={`events-feed-card__banner events-feed-card__banner--${bannerVariant(slug)}`}
    />
  );
};

const DateBadge: React.FC<{ startsAt: string }> = ({ startsAt }) => {
  const intl = useIntl();
  const date = new Date(startsAt);

  return (
    <time dateTime={startsAt} className='events-feed-card__date'>
      {/* The parts are only for the eye; screen readers get the full date */}
      <span className='sr-only'>{formatEventStart(intl, startsAt)}</span>
      <span className='events-feed-card__date__month' aria-hidden>
        {intl.formatDate(date, { month: 'short' })}
      </span>
      <span className='events-feed-card__date__day' aria-hidden>
        {intl.formatDate(date, { day: 'numeric' })}
      </span>
    </time>
  );
};

/**
 * "18:30 · Place", or the time alone. The time is only for the eye (the
 * badge's sr-only date says it); the place is read out.
 */
const Meta: React.FC<{ event: ApiLocalEventJSON }> = ({ event }) => {
  const intl = useIntl();

  return (
    <span className='events-feed-card__meta'>
      <span className='events-feed-card__meta__time' aria-hidden>
        {formatEventTime(intl, event.starts_at)}
      </span>
      {event.location && (
        <>
          <span className='events-feed-card__meta__separator' aria-hidden>
            {' · '}
          </span>
          <span className='events-feed-card__meta__location'>
            {event.location}
          </span>
        </>
      )}
    </span>
  );
};

const Attendance: React.FC<{ event: ApiLocalEventJSON }> = ({ event }) => {
  const followed = event.followed_attending;

  if (followed && followed.going_count + followed.interested_count > 0) {
    return (
      <span className='events-feed-card__attendance'>
        {followed.accounts.length > 0 && (
          <span className='events-feed-card__avatars' aria-hidden>
            {followed.accounts.slice(0, AVATARS_LIMIT).map(({ account }) => (
              <img key={account.id} src={account.avatar_static} alt='' />
            ))}
          </span>
        )}
        <span className='events-feed-card__attendance__text'>
          <FollowedAttending summary={followed} linkNames={false} />
        </span>
      </span>
    );
  }

  // No empty row: the card keeps its height either way
  if (event.going_count === 0) return null;

  return (
    <span className='events-feed-card__attendance'>
      <span className='events-feed-card__attendance__text'>
        <FormattedMessage
          id='events_feed_block.going_count'
          defaultMessage='{count, plural, one {# going} other {# going}}'
          values={{ count: event.going_count }}
        />
      </span>
    </span>
  );
};

export const EventFeedCard: React.FC<{
  event: ApiLocalEventJSON;
  /** Banner image; null until events have covers */
  coverUrl?: string | null;
}> = ({ event, coverUrl = null }) => {
  const followed = Boolean(
    event.followed_attending &&
    event.followed_attending.going_count +
      event.followed_attending.interested_count >
      0,
  );

  return (
    <li className='events-feed-block__item'>
      <Link
        to={eventPath(event.slug)}
        className={
          followed
            ? 'events-feed-card events-feed-card--followed'
            : 'events-feed-card'
        }
      >
        <Banner slug={event.slug} coverUrl={coverUrl} />

        <span className='events-feed-card__top'>
          <DateBadge startsAt={event.starts_at} />
          <span className='events-feed-card__text'>
            <span className='events-feed-card__title'>{event.title}</span>
            <Meta event={event} />
          </span>
        </span>

        <Attendance event={event} />
      </Link>
    </li>
  );
};
