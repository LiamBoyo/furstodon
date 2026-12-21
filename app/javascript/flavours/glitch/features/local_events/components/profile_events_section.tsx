// Furstodon: "Events" section on a local profile. Lists the upcoming public
// events the account is interested in or going to; private events never come
// back from the API. Renders nothing when there is nothing to show.

import { useEffect, useId, useState } from 'react';

import { FormattedMessage, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import { apiGetAccountLocalEvents } from 'flavours/glitch/api/local_events';
import type { ApiLocalEventJSON } from 'flavours/glitch/api_types/local_events';
import { useAccount } from 'flavours/glitch/hooks/useAccount';
import { useCurrentAccountId } from 'flavours/glitch/hooks/useAccountId';
import { furstodonEventsEnabled } from 'flavours/glitch/initial_state';

import { eventPath, formatEventStart } from '../utils';

const ProfileEventsList: React.FC<{ accountId: string }> = ({ accountId }) => {
  const intl = useIntl();
  const headingId = useId();
  const [events, setEvents] = useState<ApiLocalEventJSON[]>([]);

  useEffect(() => {
    const controller = new AbortController();

    apiGetAccountLocalEvents(accountId, controller.signal)
      .then(setEvents)
      .catch(() => {
        // A failing profile section should not get in the way: leave it out
        if (!controller.signal.aborted) setEvents([]);
      });

    return () => {
      controller.abort();
    };
  }, [accountId]);

  if (events.length === 0) return null;

  return (
    <section className='profile-events' aria-labelledby={headingId}>
      <h2 id={headingId} className='profile-events__title'>
        <FormattedMessage id='profile_events.title' defaultMessage='Events' />
      </h2>

      <ul className='profile-events__list'>
        {events.map((event) => (
          <li key={event.id} className='profile-events__item'>
            <Link to={eventPath(event.slug)} className='profile-events__name'>
              {event.title}
            </Link>
            <span className='profile-events__meta'>
              <time dateTime={event.starts_at}>
                {formatEventStart(intl, event.starts_at)}
              </time>
              {event.profile_participation && (
                <>
                  {' · '}
                  <span>
                    {event.profile_participation === 'going' ? (
                      <FormattedMessage
                        id='profile_events.going'
                        defaultMessage='Going'
                      />
                    ) : (
                      <FormattedMessage
                        id='profile_events.interested'
                        defaultMessage='Interested'
                      />
                    )}
                  </span>
                </>
              )}
            </span>
          </li>
        ))}
      </ul>
    </section>
  );
};

export const ProfileEventsSection: React.FC<{ accountId: string }> = ({
  accountId,
}) => {
  const account = useAccount(accountId);
  const me = useCurrentAccountId();

  // Events are signed-in only, and only local accounts can mark them
  if (!furstodonEventsEnabled || !me || !account || account.acct.includes('@'))
    return null;

  // Keyed so another profile starts from an empty list
  return <ProfileEventsList key={accountId} accountId={accountId} />;
};
