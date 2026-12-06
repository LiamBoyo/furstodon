// Furstodon: /events, the list of local events

import { useCallback, useEffect, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { PlusIcon } from '@phosphor-icons/react';
import { Helmet } from '@unhead/react/helmet';

import { apiGetLocalEvents } from 'flavours/glitch/api/local_events';
import type {
  ApiLocalEventJSON,
  LocalEventsScope,
} from 'flavours/glitch/api_types/local_events';
import { Column } from 'flavours/glitch/components/column';
import {
  ColumnHeader,
  ColumnHeaderButton,
} from 'flavours/glitch/components/column_header';
import { LoadingIndicator } from 'flavours/glitch/components/loading_indicator';
import { NotSignedInIndicator } from 'flavours/glitch/components/not_signed_in_indicator';
import { useIdentity } from 'flavours/glitch/identity_context';

import { EventListItem } from './components/event_list_item';

const messages = defineMessages({
  title: { id: 'local_events.title', defaultMessage: 'Events' },
  upcoming: { id: 'local_events.tab.upcoming', defaultMessage: 'Upcoming' },
  mine: { id: 'local_events.tab.mine', defaultMessage: 'Organized by me' },
  invited: { id: 'local_events.tab.invited', defaultMessage: 'Invitations' },
  newEvent: { id: 'local_events.new', defaultMessage: 'New event' },
});

const SCOPES: LocalEventsScope[] = ['upcoming', 'mine', 'invited'];

const LIMIT = 40;

// Results remember the tab they belong to; anything else is still loading
type State =
  | { status: 'loading' }
  | { status: 'error'; scope: LocalEventsScope }
  | { status: 'loaded'; scope: LocalEventsScope; events: ApiLocalEventJSON[] };

const EmptyMessage: React.FC<{ scope: LocalEventsScope }> = ({ scope }) => {
  switch (scope) {
    case 'mine':
      return (
        <FormattedMessage
          id='local_events.empty.mine'
          defaultMessage='You have not organized any events yet.'
        />
      );
    case 'invited':
      return (
        <FormattedMessage
          id='local_events.empty.invited'
          defaultMessage='You have no invitations to upcoming private events.'
        />
      );
    default:
      return (
        <FormattedMessage
          id='local_events.empty.upcoming'
          defaultMessage='There are no upcoming events yet.'
        />
      );
  }
};

export const LocalEvents: React.FC<{ multiColumn?: boolean }> = ({
  multiColumn,
}) => {
  const intl = useIntl();
  const { signedIn } = useIdentity();
  const [scope, setScope] = useState<LocalEventsScope>('upcoming');
  const [result, setResult] = useState<State>({ status: 'loading' });

  useEffect(() => {
    if (!signedIn) return;

    const controller = new AbortController();

    apiGetLocalEvents({ scope, limit: LIMIT }, controller.signal)
      .then((events) => {
        setResult({ status: 'loaded', scope, events });
      })
      .catch(() => {
        if (!controller.signal.aborted) setResult({ status: 'error', scope });
      });

    return () => {
      controller.abort();
    };
  }, [scope, signedIn]);

  const handleScopeClick = useCallback(
    (e: React.MouseEvent<HTMLButtonElement>) => {
      const next = e.currentTarget.value as LocalEventsScope;
      if (SCOPES.includes(next)) setScope(next);
    },
    [],
  );

  const state: State =
    result.status !== 'loading' && result.scope === scope
      ? result
      : { status: 'loading' };

  const title = intl.formatMessage(messages.title);

  return (
    <Column bindToDocument={!multiColumn} label={title}>
      <ColumnHeader
        title={title}
        withBackButton='auto'
        extraButtons={
          signedIn && (
            <ColumnHeaderButton
              as='link'
              to='/events/new'
              icon={PlusIcon}
              showTextOnDesktop
            >
              {intl.formatMessage(messages.newEvent)}
            </ColumnHeaderButton>
          )
        }
      />

      <div className='scrollable'>
        {signedIn ? (
          <div className='local-events'>
            <div className='local-events__tabs' role='group' aria-label={title}>
              {SCOPES.map((s) => (
                <button
                  key={s}
                  type='button'
                  value={s}
                  className='local-events__tab'
                  aria-pressed={scope === s}
                  onClick={handleScopeClick}
                >
                  {intl.formatMessage(messages[s])}
                </button>
              ))}
            </div>

            {state.status === 'loading' && <LoadingIndicator />}

            {state.status === 'error' && (
              <p className='local-events__notice' role='alert'>
                <FormattedMessage
                  id='local_events.error'
                  defaultMessage='Something went wrong. Please try again.'
                />
              </p>
            )}

            {state.status === 'loaded' &&
              (state.events.length === 0 ? (
                <p className='local-events__notice'>
                  <EmptyMessage scope={scope} />
                </p>
              ) : (
                <ul className='local-events__list'>
                  {state.events.map((event) => (
                    <EventListItem key={event.id} event={event} />
                  ))}
                </ul>
              ))}
          </div>
        ) : (
          <NotSignedInIndicator />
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
export default LocalEvents;
