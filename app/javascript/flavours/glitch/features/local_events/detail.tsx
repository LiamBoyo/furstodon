// Furstodon: /events/:slug, a single local event

import { useCallback, useEffect, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { useHistory, useParams } from 'react-router';
import { Link } from 'react-router-dom';

import {
  CalendarDotsIcon,
  EyeSlashIcon,
  LinkSimpleIcon,
  LockIcon,
  MapPinIcon,
} from '@phosphor-icons/react';
import { Helmet } from '@unhead/react/helmet';
import { isAxiosError } from 'axios';

import { fetchAccount } from 'flavours/glitch/actions/accounts';
import {
  apiClearLocalEventParticipation,
  apiDeleteLocalEvent,
  apiGetLocalEvent,
  apiGetLocalEventParticipants,
  apiSetLocalEventParticipation,
} from 'flavours/glitch/api/local_events';
import type {
  ApiLocalEventJSON,
  ApiLocalEventParticipantJSON,
  LocalEventParticipationStatus,
} from 'flavours/glitch/api_types/local_events';
import { Button } from 'flavours/glitch/components/button';
import { Column } from 'flavours/glitch/components/column';
import { ColumnHeader } from 'flavours/glitch/components/column_header';
import { LoadingIndicator } from 'flavours/glitch/components/loading_indicator';
import { useIdentity } from 'flavours/glitch/identity_context';
import { useAppDispatch } from 'flavours/glitch/store';

import { EventUrl } from './components/event_url';
import { FollowedAttendingSection } from './components/followed_attending_section';
import { InvitationsSection } from './components/invitations_section';
import { NameTagButton } from './components/name_tag_button';
import { eventPath, formatEventDates } from './utils';

const messages = defineMessages({
  title: { id: 'local_events.title', defaultMessage: 'Events' },
  interested: { id: 'local_events.interested', defaultMessage: 'Interested' },
  going: { id: 'local_events.going', defaultMessage: 'Going' },
  deleteConfirm: {
    id: 'local_events.delete_confirm',
    defaultMessage: 'Delete this event permanently?',
  },
});

// Results remember the slug they belong to; anything else is still loading
type State =
  | { status: 'loading' }
  | { status: 'not_found' | 'error'; slug: string }
  | { status: 'loaded'; slug: string; event: ApiLocalEventJSON };

const Participants: React.FC<{ slug: string; version: number }> = ({
  slug,
  version,
}) => {
  const [participants, setParticipants] = useState<
    ApiLocalEventParticipantJSON[] | null
  >(null);

  useEffect(() => {
    const controller = new AbortController();

    apiGetLocalEventParticipants(slug, controller.signal)
      .then(setParticipants)
      .catch(() => {
        if (!controller.signal.aborted) setParticipants([]);
      });

    return () => {
      controller.abort();
    };
  }, [slug, version]);

  if (!participants || participants.length === 0) return null;

  return (
    <section className='local-event__section'>
      <h3>
        <FormattedMessage
          id='local_events.participants'
          defaultMessage='Participants'
        />
      </h3>
      <ul className='local-event__participants'>
        {participants.map(({ account, status }) => (
          <li key={account.id}>
            <Link to={`/@${account.acct}`}>
              {account.display_name || account.username}
            </Link>{' '}
            <span className='local-event__participant-status'>
              {status === 'going' ? (
                <FormattedMessage
                  id='local_events.going'
                  defaultMessage='Going'
                />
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
    </section>
  );
};

export const LocalEventDetail: React.FC<{ multiColumn?: boolean }> = ({
  multiColumn,
}) => {
  const intl = useIntl();
  const history = useHistory();
  const dispatch = useAppDispatch();
  const { slug } = useParams<{ slug: string }>();
  const { signedIn, accountId } = useIdentity();
  const [result, setResult] = useState<State>({ status: 'loading' });
  const [busy, setBusy] = useState(false);
  const [version, setVersion] = useState(0);

  useEffect(() => {
    const controller = new AbortController();

    apiGetLocalEvent(slug, controller.signal)
      .then((event) => {
        setResult({ status: 'loaded', slug, event });
      })
      .catch((error: unknown) => {
        if (controller.signal.aborted) return;

        setResult({
          status:
            isAxiosError(error) && error.response?.status === 404
              ? 'not_found'
              : 'error',
          slug,
        });
      });

    return () => {
      controller.abort();
    };
  }, [slug]);

  const state: State =
    result.status !== 'loading' && result.slug === slug
      ? result
      : { status: 'loading' };
  const event = state.status === 'loaded' ? state.event : null;

  const handleNameTagUpdated = useCallback((updated: ApiLocalEventJSON) => {
    setResult({ status: 'loaded', slug: updated.slug, event: updated });
  }, []);

  const handleParticipation = useCallback(
    (e: React.MouseEvent<HTMLButtonElement>) => {
      if (!event) return;

      const status = e.currentTarget.value as LocalEventParticipationStatus;
      const request =
        event.participation === status
          ? apiClearLocalEventParticipation(event.slug)
          : apiSetLocalEventParticipation(event.slug, status);

      setBusy(true);
      request
        .then((updated) => {
          // Withdrawing the mark also removed the name tag taken from it
          if (event.in_my_name_tag && !updated.in_my_name_tag && accountId)
            dispatch(fetchAccount(accountId));
          setResult({ status: 'loaded', slug: updated.slug, event: updated });
          setVersion((v) => v + 1);
        })
        .catch(() => {
          setResult({ status: 'error', slug: event.slug });
        })
        .finally(() => {
          setBusy(false);
        });
    },
    [event, accountId, dispatch],
  );

  const handleDelete = useCallback(() => {
    if (!event) return;
    if (!window.confirm(intl.formatMessage(messages.deleteConfirm))) return;

    setBusy(true);
    apiDeleteLocalEvent(event.slug)
      .then(() => {
        history.push('/events');
      })
      .catch(() => {
        setBusy(false);
        setResult({ status: 'error', slug: event.slug });
      });
  }, [event, history, intl]);

  const isOrganizer = !!event && event.account.id === accountId;
  const title = event?.title ?? intl.formatMessage(messages.title);

  return (
    <Column bindToDocument={!multiColumn} label={title}>
      <ColumnHeader title={title} withBackButton='auto' />

      <div className='scrollable'>
        {state.status === 'loading' && <LoadingIndicator />}

        {state.status === 'not_found' && (
          <p className='local-events__notice'>
            <FormattedMessage
              id='local_events.not_found'
              defaultMessage='This event does not exist, or you cannot see it.'
            />
          </p>
        )}

        {state.status === 'error' && (
          <p className='local-events__notice' role='alert'>
            <FormattedMessage
              id='local_events.error'
              defaultMessage='Something went wrong. Please try again.'
            />
          </p>
        )}

        {event && (
          <article className='local-event'>
            {event.hidden && (
              <p className='local-event__callout' role='status'>
                <EyeSlashIcon aria-hidden />{' '}
                <FormattedMessage
                  id='local_events.hidden_notice'
                  defaultMessage='Moderators have hidden this event. Only you can see it.'
                />
              </p>
            )}

            <h2 className='local-event__title'>
              {event.title}
              {event.short_tag && (
                <>
                  {' '}
                  <span className='local-event__short-tag'>
                    {event.short_tag}
                  </span>
                </>
              )}
            </h2>

            <ul className='local-event__facts'>
              <li>
                <CalendarDotsIcon aria-hidden />{' '}
                <time dateTime={event.starts_at}>
                  {formatEventDates(intl, event)}
                </time>
              </li>
              {event.location && (
                <li>
                  <MapPinIcon aria-hidden /> {event.location}
                </li>
              )}
              {event.url && (
                <li>
                  <LinkSimpleIcon aria-hidden /> <EventUrl url={event.url} />
                </li>
              )}
              {event.visibility === 'private' && (
                <li>
                  <LockIcon aria-hidden />{' '}
                  <FormattedMessage
                    id='local_events.private_notice'
                    defaultMessage='Private event: only invited accounts can see it.'
                  />
                </li>
              )}
            </ul>

            <p className='local-event__organizer'>
              <FormattedMessage
                id='local_events.organized_by'
                defaultMessage='Organized by {name}'
                values={{
                  name: (
                    <Link to={`/@${event.account.acct}`}>
                      {event.account.display_name || event.account.username}
                    </Link>
                  ),
                }}
              />
            </p>

            {event.description && (
              <p className='local-event__description'>{event.description}</p>
            )}

            <p className='local-event__counts'>
              <FormattedMessage
                id='local_events.counts'
                defaultMessage='{interested} interested · {going} going'
                values={{
                  interested: event.interested_count,
                  going: event.going_count,
                }}
              />
            </p>

            {signedIn && !event.ended && (
              <div className='local-event__actions'>
                {(['interested', 'going'] as const).map((status) => (
                  <Button
                    key={status}
                    value={status}
                    variant={event.participation === status ? 'solid' : 'tonal'}
                    color={
                      event.participation === status ? 'accent' : 'neutral'
                    }
                    aria-pressed={event.participation === status}
                    disabled={busy}
                    onClick={handleParticipation}
                  >
                    {intl.formatMessage(messages[status])}
                  </Button>
                ))}
              </div>
            )}

            {signedIn && (
              <NameTagButton event={event} onUpdated={handleNameTagUpdated} />
            )}

            {event.ended && (
              <p className='local-events__notice'>
                <FormattedMessage
                  id='local_events.ended'
                  defaultMessage='This event is over.'
                />
              </p>
            )}

            {isOrganizer && (
              <div className='local-event__actions'>
                <Button
                  as='link'
                  to={`${eventPath(event.slug)}/edit`}
                  variant='ghost'
                >
                  <FormattedMessage
                    id='local_events.edit'
                    defaultMessage='Edit'
                  />
                </Button>
                <Button
                  variant='ghost'
                  color='destructive'
                  disabled={busy}
                  onClick={handleDelete}
                >
                  <FormattedMessage
                    id='local_events.delete'
                    defaultMessage='Delete'
                  />
                </Button>
              </div>
            )}

            {signedIn && (
              <FollowedAttendingSection key={event.slug} event={event} />
            )}

            {signedIn && <Participants slug={event.slug} version={version} />}

            {isOrganizer && event.visibility === 'private' && (
              <InvitationsSection slug={event.slug} />
            )}
          </article>
        )}
      </div>

      <Helmet>
        <title>{title}</title>
        <meta name='robots' content='noindex' />
      </Helmet>
    </Column>
  );
};

// eslint-disable-next-line import/no-default-export
export default LocalEventDetail;
