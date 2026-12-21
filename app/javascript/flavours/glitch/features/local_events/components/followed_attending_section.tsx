// Furstodon: followed accounts going to or interested in an event, on the
// event page. "N other accounts you follow" opens the full list
// (/api/v1/local_events/:slug/followed_participants).

import { useCallback, useEffect, useState } from 'react';

import { FormattedMessage } from 'react-intl';

import { Link } from 'react-router-dom';

import { apiGetLocalEventFollowedParticipants } from 'flavours/glitch/api/local_events';
import type {
  ApiLocalEventJSON,
  ApiLocalEventParticipantJSON,
} from 'flavours/glitch/api_types/local_events';

import { FollowedAttending } from './followed_attending';

type ListState =
  | { status: 'closed' }
  | { status: 'loading' }
  | { status: 'error' }
  | { status: 'loaded'; participants: ApiLocalEventParticipantJSON[] };

const FollowedParticipantsList: React.FC<{
  participants: ApiLocalEventParticipantJSON[];
}> = ({ participants }) => (
  <ul className='local-event__participants'>
    {participants.map(({ account, status }) => (
      <li key={account.id}>
        <Link to={`/@${account.acct}`}>
          <bdi>{account.display_name || account.username}</bdi>
        </Link>{' '}
        <span className='local-event__participant-status'>
          {status === 'going' ? (
            <FormattedMessage id='local_events.going' defaultMessage='Going' />
          ) : (
            <FormattedMessage
              id='local_events.interested'
              defaultMessage='Interested'
            />
          )}
        </span>
      </li>
    ))}
  </ul>
);

/** Render with key={event.slug}, so another event starts with the list closed */
export const FollowedAttendingSection: React.FC<{
  event: ApiLocalEventJSON;
}> = ({ event }) => {
  const [list, setList] = useState<ListState>({ status: 'closed' });
  const expanded = list.status === 'loading' || list.status === 'loaded';

  useEffect(() => {
    if (list.status !== 'loading') return;

    const controller = new AbortController();

    apiGetLocalEventFollowedParticipants(event.slug, controller.signal)
      .then((participants) => {
        setList({ status: 'loaded', participants });
      })
      .catch(() => {
        if (!controller.signal.aborted) setList({ status: 'error' });
      });

    return () => {
      controller.abort();
    };
  }, [list.status, event.slug]);

  // Opens the full list (again after an error), or closes it
  const handleShowAll = useCallback(() => {
    setList((current) => {
      if (current.status === 'loaded') return { status: 'closed' };
      if (current.status === 'loading') return current;
      return { status: 'loading' };
    });
  }, []);

  if (!event.followed_attending) return null;

  return (
    <section
      className='local-event__section local-event__followed'
      aria-busy={list.status === 'loading'}
    >
      <p className='local-event__followed-summary'>
        <FollowedAttending
          summary={event.followed_attending}
          onShowAll={handleShowAll}
          showAllExpanded={expanded}
        />
      </p>

      {list.status === 'error' && (
        <p className='local-events__notice'>
          <FormattedMessage
            id='followed_attending.load_error'
            defaultMessage='The list could not be loaded.'
          />
        </p>
      )}

      {list.status === 'loaded' && (
        <FollowedParticipantsList participants={list.participants} />
      )}
    </section>
  );
};
