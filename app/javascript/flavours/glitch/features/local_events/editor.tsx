// Furstodon: /events/new and /events/:slug/edit

import { useCallback, useEffect, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { useHistory, useParams } from 'react-router';

import { Helmet } from '@unhead/react/helmet';
import { isAxiosError } from 'axios';

import {
  apiCreateLocalEvent,
  apiGetLocalEvent,
  apiUpdateLocalEvent,
} from 'flavours/glitch/api/local_events';
import type {
  ApiLocalEventPayload,
  LocalEventVisibility,
} from 'flavours/glitch/api_types/local_events';
import { Button } from 'flavours/glitch/components/button';
import { Column } from 'flavours/glitch/components/column';
import { ColumnHeader } from 'flavours/glitch/components/column_header';
import { LoadingIndicator } from 'flavours/glitch/components/loading_indicator';
import { NotSignedInIndicator } from 'flavours/glitch/components/not_signed_in_indicator';
import { useIdentity } from 'flavours/glitch/identity_context';

import {
  eventPath,
  fromDateTimeLocalValue,
  toDateTimeLocalValue,
} from './utils';

// Same limits as LocalEvent on the server
const TITLE_MAX = 100;
const SHORT_TAG_MAX = 12;
// How a name tag looks; the prefix is added automatically
const NAME_TAG_EXAMPLE = '\u{1F51C} MFF';
const DESCRIPTION_MAX = 5000;
const LOCATION_MAX = 255;
const URL_MAX = 2048;

const messages = defineMessages({
  newTitle: {
    id: 'local_events.editor.new_title',
    defaultMessage: 'New event',
  },
  editTitle: {
    id: 'local_events.editor.edit_title',
    defaultMessage: 'Edit event',
  },
  title: { id: 'local_events.editor.title', defaultMessage: 'Title' },
  shortTag: {
    id: 'local_events.editor.short_tag',
    defaultMessage: 'Short name (e.g. MFF)',
  },
  shortTagHint: {
    id: 'local_events.editor.short_tag_hint',
    defaultMessage:
      'Recommended. Shown after people’s names in the clickable event tag, like {example}. Plain text, at most 12 characters.',
  },
  description: {
    id: 'local_events.editor.description',
    defaultMessage: 'Description',
  },
  startsAt: { id: 'local_events.editor.starts_at', defaultMessage: 'Starts' },
  endsAt: {
    id: 'local_events.editor.ends_at',
    defaultMessage: 'Ends (optional)',
  },
  location: {
    id: 'local_events.editor.location',
    defaultMessage: 'Location (optional)',
  },
  url: { id: 'local_events.editor.url', defaultMessage: 'Link (optional)' },
  visibility: {
    id: 'local_events.editor.visibility',
    defaultMessage: 'Who can see it?',
  },
  public: {
    id: 'local_events.editor.visibility_public',
    defaultMessage: 'Public: everyone on this server',
  },
  private: {
    id: 'local_events.editor.visibility_private',
    defaultMessage: 'Private: only people you invite',
  },
  localOnly: {
    id: 'local_events.editor.local_only',
    defaultMessage:
      'Events stay on this server: they are not shared with other servers in the fediverse.',
  },
  endBeforeStart: {
    id: 'local_events.editor.end_before_start',
    defaultMessage: 'The end cannot be before the start.',
  },
  forbidden: {
    id: 'local_events.editor.forbidden',
    defaultMessage: 'You cannot create events.',
  },
  error: {
    id: 'local_events.error',
    defaultMessage: 'Something went wrong. Please try again.',
  },
});

interface FormState {
  title: string;
  shortTag: string;
  description: string;
  startsAt: string;
  endsAt: string;
  location: string;
  url: string;
  visibility: LocalEventVisibility;
}

const EMPTY_FORM: FormState = {
  title: '',
  shortTag: '',
  description: '',
  startsAt: '',
  endsAt: '',
  location: '',
  url: '',
  visibility: 'public',
};

// 422 responses look like { error: { error: 'Validation failed: …', details } }
const apiErrorMessage = (error: unknown) => {
  if (!isAxiosError<{ error?: string | { error?: string } }>(error))
    return null;

  const payload = error.response?.data.error;

  if (typeof payload === 'string') return payload;

  return payload?.error ?? null;
};

export const LocalEventEditor: React.FC<{ multiColumn?: boolean }> = ({
  multiColumn,
}) => {
  const intl = useIntl();
  const history = useHistory();
  const { slug } = useParams<{ slug?: string }>();
  const { signedIn, accountId } = useIdentity();
  const [form, setForm] = useState<FormState>(EMPTY_FORM);
  const [loading, setLoading] = useState(!!slug);
  const [notFound, setNotFound] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!slug || !signedIn) return;

    const controller = new AbortController();

    apiGetLocalEvent(slug, controller.signal)
      .then((event) => {
        if (event.account.id !== accountId) {
          setNotFound(true);
        } else {
          setForm({
            title: event.title,
            shortTag: event.short_tag ?? '',
            description: event.description,
            startsAt: toDateTimeLocalValue(event.starts_at),
            endsAt: toDateTimeLocalValue(event.ends_at),
            location: event.location,
            url: event.url ?? '',
            visibility: event.visibility,
          });
        }
        setLoading(false);
      })
      .catch(() => {
        if (controller.signal.aborted) return;
        setNotFound(true);
        setLoading(false);
      });

    return () => {
      controller.abort();
    };
  }, [slug, signedIn, accountId]);

  const handleChange = useCallback(
    (
      e: React.ChangeEvent<
        HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement
      >,
    ) => {
      const { name, value } = e.target;
      setForm((prev) => ({ ...prev, [name]: value }));
    },
    [],
  );

  const handleSubmit = useCallback<React.SubmitEventHandler<HTMLFormElement>>(
    (e) => {
      e.preventDefault();

      const startsAt = fromDateTimeLocalValue(form.startsAt);
      const endsAt = fromDateTimeLocalValue(form.endsAt);

      if (startsAt && endsAt && endsAt < startsAt) {
        setError(intl.formatMessage(messages.endBeforeStart));
        return;
      }

      const payload: ApiLocalEventPayload = {
        title: form.title.trim(),
        // The server also normalizes whitespace and drops unsafe characters
        short_tag: form.shortTag.trim() || null,
        description: form.description.trim(),
        starts_at: startsAt ?? '',
        ends_at: endsAt,
        location: form.location.trim(),
        url: form.url.trim() || null,
        visibility: form.visibility,
      };

      setBusy(true);
      setError(null);

      (slug ? apiUpdateLocalEvent(slug, payload) : apiCreateLocalEvent(payload))
        .then((event) => {
          history.push(eventPath(event.slug));
        })
        .catch((err: unknown) => {
          setBusy(false);
          setError(
            isAxiosError(err) && err.response?.status === 403
              ? intl.formatMessage(messages.forbidden)
              : (apiErrorMessage(err) ?? intl.formatMessage(messages.error)),
          );
        });
    },
    [form, slug, history, intl],
  );

  const title = intl.formatMessage(
    slug ? messages.editTitle : messages.newTitle,
  );

  let content: React.ReactNode;

  if (!signedIn) {
    content = <NotSignedInIndicator />;
  } else if (loading) {
    content = <LoadingIndicator />;
  } else if (notFound) {
    content = (
      <p className='local-events__notice'>
        <FormattedMessage
          id='local_events.not_found'
          defaultMessage='This event does not exist, or you cannot see it.'
        />
      </p>
    );
  } else {
    content = (
      <form className='local-events__form' onSubmit={handleSubmit}>
        <p className='local-events__hint'>
          {intl.formatMessage(messages.localOnly)}
        </p>

        <div className='local-events__form__row local-events__form__row--title'>
          <label>
            {intl.formatMessage(messages.title)}
            <input
              type='text'
              name='title'
              value={form.title}
              onChange={handleChange}
              maxLength={TITLE_MAX}
              required
            />
          </label>

          <label>
            {intl.formatMessage(messages.shortTag)}
            <input
              type='text'
              name='shortTag'
              value={form.shortTag}
              onChange={handleChange}
              maxLength={SHORT_TAG_MAX}
              placeholder='MFF'
              aria-describedby='local-event-short-tag-hint'
            />
          </label>
        </div>
        <p id='local-event-short-tag-hint' className='local-events__hint'>
          {intl.formatMessage(messages.shortTagHint, {
            example: NAME_TAG_EXAMPLE,
          })}
        </p>

        <label>
          {intl.formatMessage(messages.description)}
          <textarea
            name='description'
            value={form.description}
            onChange={handleChange}
            maxLength={DESCRIPTION_MAX}
            rows={6}
          />
        </label>

        <div className='local-events__form__row'>
          <label>
            {intl.formatMessage(messages.startsAt)}
            <input
              type='datetime-local'
              name='startsAt'
              value={form.startsAt}
              onChange={handleChange}
              required
            />
          </label>

          <label>
            {intl.formatMessage(messages.endsAt)}
            <input
              type='datetime-local'
              name='endsAt'
              value={form.endsAt}
              min={form.startsAt || undefined}
              onChange={handleChange}
            />
          </label>
        </div>

        <label>
          {intl.formatMessage(messages.location)}
          <input
            type='text'
            name='location'
            value={form.location}
            onChange={handleChange}
            maxLength={LOCATION_MAX}
          />
        </label>

        <label>
          {intl.formatMessage(messages.url)}
          <input
            type='url'
            name='url'
            value={form.url}
            onChange={handleChange}
            maxLength={URL_MAX}
            placeholder='https://'
          />
        </label>

        <label>
          {intl.formatMessage(messages.visibility)}
          <select
            name='visibility'
            value={form.visibility}
            onChange={handleChange}
          >
            <option value='public'>
              {intl.formatMessage(messages.public)}
            </option>
            <option value='private'>
              {intl.formatMessage(messages.private)}
            </option>
          </select>
        </label>

        {error && (
          <p className='local-events__notice' role='alert'>
            {error}
          </p>
        )}

        <div className='local-event__actions'>
          <Button type='submit' variant='solid' color='accent' loading={busy}>
            <FormattedMessage
              id='local_events.editor.save'
              defaultMessage='Save'
            />
          </Button>
        </div>
      </form>
    );
  }

  return (
    <Column bindToDocument={!multiColumn} label={title}>
      <ColumnHeader title={title} withBackButton='auto' />

      <div className='scrollable'>{content}</div>

      <Helmet>
        <title>{title}</title>
        <meta name='robots' content='noindex' />
      </Helmet>
    </Column>
  );
};

// eslint-disable-next-line import/no-default-export
export default LocalEventEditor;
