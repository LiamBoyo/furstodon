// Furstodon: the organizer of a private event manages who is invited

import { useCallback, useEffect, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import { isAxiosError } from 'axios';

import {
  apiGetLocalEventInvitations,
  apiInviteToLocalEvent,
  apiLookupAccount,
  apiRemoveLocalEventInvitation,
} from 'flavours/glitch/api/local_events';
import type { ApiAccountJSON } from 'flavours/glitch/api_types/accounts';
import { Button } from 'flavours/glitch/components/button';

const messages = defineMessages({
  username: {
    id: 'local_events.invite.username',
    defaultMessage: 'Username on this server',
  },
  notFound: {
    id: 'local_events.invite.not_found',
    defaultMessage: 'No account with this username on this server.',
  },
  error: {
    id: 'local_events.error',
    defaultMessage: 'Something went wrong. Please try again.',
  },
});

export const InvitationsSection: React.FC<{ slug: string }> = ({ slug }) => {
  const intl = useIntl();
  const [accounts, setAccounts] = useState<ApiAccountJSON[]>([]);
  const [username, setUsername] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const controller = new AbortController();

    apiGetLocalEventInvitations(slug, controller.signal)
      .then(setAccounts)
      .catch(() => {
        if (!controller.signal.aborted)
          setError(intl.formatMessage(messages.error));
      });

    return () => {
      controller.abort();
    };
  }, [slug, intl]);

  const handleUsernameChange = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      setUsername(e.target.value);
    },
    [],
  );

  const handleInvite = useCallback<React.SubmitEventHandler<HTMLFormElement>>(
    (e) => {
      e.preventDefault();

      const acct = username.trim().replace(/^@/, '');
      if (!acct) return;

      setBusy(true);
      setError(null);

      apiLookupAccount(acct)
        .then((account) => apiInviteToLocalEvent(slug, account.id))
        .then((account) => {
          setAccounts((prev) =>
            prev.some((a) => a.id === account.id) ? prev : [...prev, account],
          );
          setUsername('');
        })
        .catch((err: unknown) => {
          setError(
            intl.formatMessage(
              isAxiosError(err) && err.response?.status === 404
                ? messages.notFound
                : messages.error,
            ),
          );
        })
        .finally(() => {
          setBusy(false);
        });
    },
    [slug, username, intl],
  );

  const handleRemove = useCallback(
    (e: React.MouseEvent<HTMLButtonElement>) => {
      const accountId = e.currentTarget.value;

      setBusy(true);
      apiRemoveLocalEventInvitation(slug, accountId)
        .then(() => {
          setAccounts((prev) => prev.filter((a) => a.id !== accountId));
        })
        .catch(() => {
          setError(intl.formatMessage(messages.error));
        })
        .finally(() => {
          setBusy(false);
        });
    },
    [slug, intl],
  );

  return (
    <section className='local-event__section'>
      <h3>
        <FormattedMessage
          id='local_events.invitations'
          defaultMessage='Invited accounts'
        />
      </h3>

      {accounts.length > 0 && (
        <ul className='local-event__participants'>
          {accounts.map((account) => (
            <li key={account.id}>
              <Link to={`/@${account.acct}`}>
                {account.display_name || account.username}
              </Link>{' '}
              <Button
                size='xs'
                variant='ghost'
                color='destructive'
                value={account.id}
                disabled={busy}
                onClick={handleRemove}
              >
                <FormattedMessage
                  id='local_events.invite.remove'
                  defaultMessage='Remove'
                />
              </Button>
            </li>
          ))}
        </ul>
      )}

      <form className='local-event__invite' onSubmit={handleInvite}>
        <input
          type='text'
          value={username}
          onChange={handleUsernameChange}
          placeholder={intl.formatMessage(messages.username)}
          aria-label={intl.formatMessage(messages.username)}
          disabled={busy}
        />
        <Button type='submit' disabled={busy || !username.trim()}>
          <FormattedMessage id='local_events.invite' defaultMessage='Invite' />
        </Button>
      </form>

      {error && (
        <p className='local-events__notice' role='alert'>
          {error}
        </p>
      )}
    </section>
  );
};
