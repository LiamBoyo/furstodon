// Furstodon: "Name tag" section of the profile editor: see or remove the
// current tag, or set a custom plain-text one without a link. A tag taken
// from an event is set on the event page. The tag is local to this server,
// so it has its own endpoint instead of /api/v1/profile, whose update would
// federate an ActivityPub Update.

import { useCallback, useEffect, useId, useState } from 'react';

import {
  FormattedDate,
  FormattedMessage,
  defineMessages,
  useIntl,
} from 'react-intl';

import { fetchAccount } from 'flavours/glitch/actions/accounts';
import {
  apiClearNameTag,
  nameTagErrorMessage,
  apiGetNameTag,
  apiSetCustomNameTag,
} from 'flavours/glitch/api/name_tags';
import type { ApiNameTagSettingsJSON } from 'flavours/glitch/api_types/name_tags';
import { Button } from 'flavours/glitch/components/button';
import { TextInputField } from 'flavours/glitch/components/form_fields';
import { nameTagLabel } from 'flavours/glitch/components/name_tag';
import { AccountEditSection } from 'flavours/glitch/features/account_edit/components/section';
import { useIdentity } from 'flavours/glitch/identity_context';
import { furstodonNameTagsEnabled } from 'flavours/glitch/initial_state';
import { useAppDispatch } from 'flavours/glitch/store';

const messages = defineMessages({
  title: { id: 'name_tag.settings.title', defaultMessage: 'Name tag' },
  textLabel: { id: 'name_tag.settings.text', defaultMessage: 'Your own tag' },
});

/** End of the chosen day in the browser's time zone, as ISO 8601 */
const endOfDay = (date: string) => new Date(`${date}T23:59:59`).toISOString();

const NameTagSettingsForm: React.FC = () => {
  const intl = useIntl();
  const dispatch = useAppDispatch();
  const { accountId } = useIdentity();
  const expiryId = useId();
  const [settings, setSettings] = useState<ApiNameTagSettingsJSON | null>(null);
  const [text, setText] = useState('');
  const [expiry, setExpiry] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    const controller = new AbortController();

    apiGetNameTag(controller.signal)
      .then(setSettings)
      .catch(() => {
        // Leave the section out rather than show a wrong state
      });

    return () => {
      controller.abort();
    };
  }, []);

  const save = useCallback(
    (request: Promise<ApiNameTagSettingsJSON>, onSuccess?: () => void) => {
      setBusy(true);
      setError(null);
      setFailed(false);

      request
        .then((updated) => {
          setSettings(updated);
          onSuccess?.();
          // Names are shown from the account in the store
          if (accountId) dispatch(fetchAccount(accountId));
        })
        .catch((e: unknown) => {
          setError(nameTagErrorMessage(e));
          setFailed(true);
        })
        .finally(() => {
          setBusy(false);
        });
    },
    [accountId, dispatch],
  );

  const handleRemove = useCallback(() => {
    save(apiClearNameTag());
  }, [save]);

  const handleSubmit = useCallback(
    (e: React.SyntheticEvent<HTMLFormElement>) => {
      e.preventDefault();

      save(
        apiSetCustomNameTag(text.trim(), expiry ? endOfDay(expiry) : null),
        () => {
          setText('');
          setExpiry('');
        },
      );
    },
    [save, text, expiry],
  );

  const handleTextChange = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      setText(e.target.value);
    },
    [],
  );

  const handleExpiryChange = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      setExpiry(e.target.value);
    },
    [],
  );

  if (!settings) return null;

  const tag = settings.name_tag;

  return (
    <AccountEditSection title={messages.title}>
      <div className='name-tag-settings'>
        {tag ? (
          <div className='name-tag-settings__current'>
            <span className='name-tag'>{nameTagLabel(tag.text)}</span>
            <span className='name-tag-settings__meta'>
              {tag.source === 'event' ? (
                <FormattedMessage
                  id='name_tag.settings.from_event'
                  defaultMessage='From an event'
                />
              ) : (
                <FormattedMessage
                  id='name_tag.settings.custom'
                  defaultMessage='Your own text'
                />
              )}
              {tag.expires_at && (
                <>
                  {' · '}
                  <FormattedMessage
                    id='name_tag.settings.expires'
                    defaultMessage='shown until {date}'
                    values={{
                      date: (
                        <FormattedDate
                          value={tag.expires_at}
                          year='numeric'
                          month='short'
                          day='numeric'
                          hour='2-digit'
                          minute='2-digit'
                        />
                      ),
                    }}
                  />
                </>
              )}
            </span>
            <Button
              size='sm'
              variant='tonal'
              onClick={handleRemove}
              disabled={busy}
            >
              <FormattedMessage
                id='name_tag.settings.remove'
                defaultMessage='Remove'
              />
            </Button>
          </div>
        ) : (
          <p className='name-tag-settings__meta'>
            <FormattedMessage
              id='name_tag.settings.none'
              defaultMessage='You have no name tag.'
            />
          </p>
        )}

        <p className='name-tag-settings__meta'>
          <FormattedMessage
            id='name_tag.settings.event_hint'
            defaultMessage='To show an event you are interested in or going to, use "Show in my name" on the event page. It links to the event and disappears a day after it ends.'
          />
        </p>

        {settings.can_set && (
          <form className='name-tag-settings__form' onSubmit={handleSubmit}>
            <TextInputField
              label={intl.formatMessage(messages.textLabel)}
              hint={
                <FormattedMessage
                  id='name_tag.settings.text_hint'
                  defaultMessage='Plain text without a link, at most {limit} characters. {prefix} is added in front of it.'
                  values={{
                    limit: settings.text_length_limit,
                    prefix: nameTagLabel('').trim(),
                  }}
                />
              }
              value={text}
              onChange={handleTextChange}
              maxLength={settings.text_length_limit}
              required={false}
              disabled={busy}
            />

            <label className='name-tag-settings__expiry' htmlFor={expiryId}>
              <FormattedMessage
                id='name_tag.settings.expiry'
                defaultMessage='Hide after (optional)'
              />
              <input
                id={expiryId}
                type='date'
                value={expiry}
                onChange={handleExpiryChange}
                disabled={busy}
              />
            </label>

            <Button type='submit' disabled={busy || text.trim() === ''}>
              <FormattedMessage
                id='name_tag.settings.save'
                defaultMessage='Save tag'
              />
            </Button>
          </form>
        )}

        {failed && (
          <p className='name-tag-settings__error' role='alert'>
            {error ?? (
              <FormattedMessage
                id='name_tag.settings.error'
                defaultMessage='The name tag could not be changed.'
              />
            )}
          </p>
        )}
      </div>
    </AccountEditSection>
  );
};

/** Shown to users who may set a tag (see FURSTODON_NAME_TAGS_ENABLED) */
export const NameTagSettings: React.FC = () =>
  furstodonNameTagsEnabled ? <NameTagSettingsForm /> : null;
