// Furstodon: "Commissions" section of the profile editor: status (open,
// closed, hidden), an optional plain-text note and an optional http(s) link.
// The status is local to this server, so it has its own endpoint instead of
// /api/v1/profile, whose update would federate an ActivityPub Update.

import { useCallback, useEffect, useState } from 'react';

import { FormattedMessage, defineMessages, useIntl } from 'react-intl';

import { fetchAccount } from 'flavours/glitch/actions/accounts';
import {
  apiGetCommission,
  apiUpdateCommission,
  commissionErrorMessage,
} from 'flavours/glitch/api/commissions';
import type {
  ApiCommissionSettingsJSON,
  ApiCommissionStatus,
} from 'flavours/glitch/api_types/commissions';
import { Button } from 'flavours/glitch/components/button';
import {
  SelectField,
  TextAreaField,
  TextInputField,
} from 'flavours/glitch/components/form_fields';
import { AccountEditSection } from 'flavours/glitch/features/account_edit/components/section';
import { useIdentity } from 'flavours/glitch/identity_context';
import { furstodonCommissionsEnabled } from 'flavours/glitch/initial_state';
import { useAppDispatch } from 'flavours/glitch/store';

const messages = defineMessages({
  title: { id: 'commission.settings.title', defaultMessage: 'Commissions' },
  status: { id: 'commission.settings.status', defaultMessage: 'Status' },
  hidden: {
    id: 'commission.settings.hidden',
    defaultMessage: 'Hidden (nothing is shown)',
  },
  open: { id: 'commission.settings.open', defaultMessage: 'Open' },
  closed: { id: 'commission.settings.closed', defaultMessage: 'Closed' },
  note: { id: 'commission.settings.note', defaultMessage: 'Note' },
  url: { id: 'commission.settings.url', defaultMessage: 'Link' },
});

const STATUSES: ApiCommissionStatus[] = ['hidden', 'open', 'closed'];

const isStatus = (value: string): value is ApiCommissionStatus =>
  (STATUSES as string[]).includes(value);

const CommissionSettingsForm: React.FC = () => {
  const intl = useIntl();
  const dispatch = useAppDispatch();
  const { accountId } = useIdentity();
  const [settings, setSettings] = useState<ApiCommissionSettingsJSON | null>(
    null,
  );
  const [status, setStatus] = useState<ApiCommissionStatus>('hidden');
  const [note, setNote] = useState('');
  const [url, setUrl] = useState('');
  const [busy, setBusy] = useState(false);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);

  const load = useCallback((data: ApiCommissionSettingsJSON) => {
    setSettings(data);
    setStatus(data.commission.status);
    setNote(data.commission.note ?? '');
    setUrl(data.commission.url ?? '');
  }, []);

  useEffect(() => {
    const controller = new AbortController();

    apiGetCommission(controller.signal)
      .then(load)
      .catch(() => {
        // Leave the section out rather than show a wrong state
      });

    return () => {
      controller.abort();
    };
  }, [load]);

  const handleSubmit = useCallback(
    (e: React.SyntheticEvent<HTMLFormElement>) => {
      e.preventDefault();

      setBusy(true);
      setSaved(false);
      setError(null);
      setFailed(false);

      apiUpdateCommission({ status, note: note.trim(), url: url.trim() })
        .then((updated) => {
          load(updated);
          setSaved(true);
          // The profile header shows the status from the account in the store
          if (accountId) dispatch(fetchAccount(accountId));
        })
        .catch((err: unknown) => {
          setError(commissionErrorMessage(err));
          setFailed(true);
        })
        .finally(() => {
          setBusy(false);
        });
    },
    [status, note, url, load, accountId, dispatch],
  );

  const handleStatusChange = useCallback(
    (e: React.ChangeEvent<HTMLSelectElement>) => {
      if (isStatus(e.target.value)) setStatus(e.target.value);
      setSaved(false);
    },
    [],
  );

  const handleNoteChange = useCallback(
    (e: React.ChangeEvent<HTMLTextAreaElement>) => {
      setNote(e.target.value);
      setSaved(false);
    },
    [],
  );

  const handleUrlChange = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      setUrl(e.target.value);
      setSaved(false);
    },
    [],
  );

  if (!settings?.can_set) return null;

  return (
    <AccountEditSection title={messages.title}>
      <form className='commission-settings' onSubmit={handleSubmit}>
        <p className='commission-settings__meta'>
          <FormattedMessage
            id='commission.settings.hint'
            defaultMessage='Shown in your profile header on this server only. It is not sent to other servers.'
          />
        </p>

        <SelectField
          label={intl.formatMessage(messages.status)}
          value={status}
          onChange={handleStatusChange}
          disabled={busy}
        >
          {STATUSES.map((value) => (
            <option key={value} value={value}>
              {intl.formatMessage(messages[value])}
            </option>
          ))}
        </SelectField>

        <TextAreaField
          label={intl.formatMessage(messages.note)}
          hint={
            <FormattedMessage
              id='commission.settings.note_hint'
              defaultMessage='Plain text, no links, at most {limit} characters ({count}/{limit}).'
              values={{
                limit: settings.note_length_limit,
                count: note.trim().length,
              }}
            />
          }
          value={note}
          onChange={handleNoteChange}
          maxLength={settings.note_length_limit}
          rows={3}
          required={false}
          disabled={busy}
        />

        <TextInputField
          type='url'
          label={intl.formatMessage(messages.url)}
          hint={
            <FormattedMessage
              id='commission.settings.url_hint'
              defaultMessage='An http:// or https:// address, e.g. your terms or price list.'
            />
          }
          value={url}
          onChange={handleUrlChange}
          maxLength={settings.url_length_limit}
          placeholder='https://'
          required={false}
          disabled={busy}
        />

        <div className='commission-settings__actions'>
          <Button type='submit' disabled={busy}>
            <FormattedMessage
              id='commission.settings.save'
              defaultMessage='Save'
            />
          </Button>

          {saved && (
            <span className='commission-settings__meta' role='status'>
              <FormattedMessage
                id='commission.settings.saved'
                defaultMessage='Saved.'
              />
            </span>
          )}
        </div>

        {failed && (
          <p className='commission-settings__error' role='alert'>
            {error ?? (
              <FormattedMessage
                id='commission.settings.error'
                defaultMessage='The commission status could not be saved.'
              />
            )}
          </p>
        )}
      </form>
    </AccountEditSection>
  );
};

/** Shown to users who may set a status (see FURSTODON_COMMISSIONS_ENABLED) */
export const CommissionSettings: React.FC = () =>
  furstodonCommissionsEnabled ? <CommissionSettingsForm /> : null;
