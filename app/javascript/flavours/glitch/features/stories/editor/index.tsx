// Furstodon: /stories/new, posts a story: a picture or a coloured text. The
// preview shows what the server will make of it: a 9:16 cut of the middle.

import { useCallback, useEffect, useRef, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { Prompt } from 'react-router';
import { Link } from 'react-router-dom';

import { ImageIcon, TextAaIcon, XIcon } from '@phosphor-icons/react';
import { Helmet } from '@unhead/react/helmet';

import { showAlert } from 'flavours/glitch/actions/alerts';
import {
  apiCreateStory,
  apiGetCloseFriendsSummary,
  apiSearchLocalAccounts,
} from 'flavours/glitch/api/stories';
import type { ApiAccountJSON } from 'flavours/glitch/api_types/accounts';
import type {
  StoryKind,
  StoryVisibility,
} from 'flavours/glitch/api_types/stories';
import { Button, IconButton } from 'flavours/glitch/components/button';
import { Column } from 'flavours/glitch/components/column';
import { ColumnHeader } from 'flavours/glitch/components/column_header';
import {
  CheckboxField,
  EmojiTextAreaField,
  EmojiTextInputField,
  Fieldset,
  RadioButtonField,
  TextAreaField,
} from 'flavours/glitch/components/form_fields';
import { RangeInputField } from 'flavours/glitch/components/form_fields/range_input_field';
import { useAppHistory } from 'flavours/glitch/components/router';
import { useConfirmBeforePageClose } from 'flavours/glitch/hooks/useConfirmBeforePageClose';
import {
  furstodonStoriesMaxImageSize,
  me,
} from 'flavours/glitch/initial_state';
import { useAppDispatch } from 'flavours/glitch/store';

import { AccountSearch } from '../account_search';
import { StoryCanvas } from '../canvas';
import type { StoryContent } from '../canvas';
import { BACKGROUNDS, DEFAULT_TEXT_COLOR } from '../colors';
import { loadStoryTray, useStoryTray } from '../tray_store';

import { BackgroundPicker, TextColorPicker } from './color_picker';
import { parseStoryError } from './errors';
import type { StoryError } from './errors';
import classes from './styles.module.scss';

// Same limits as Story on the server
const CAPTION_MAX = 500;
const OVERLAY_MAX = 120;
const DESCRIPTION_MAX = 1500;
const MAX_TAGS = 5;
const IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'];

const messages = defineMessages({
  title: { id: 'furstodon.stories.create', defaultMessage: 'New story' },
  leave: {
    id: 'furstodon.stories.editor.leave',
    defaultMessage: 'Your story has not been posted. Leave anyway?',
  },
  posted: {
    id: 'furstodon.stories.editor.posted',
    defaultMessage:
      'Story posted. {count, plural, =0 {You cannot post more today.} other {You can post # more today.}}',
  },
  imageType: {
    id: 'furstodon.stories.editor.image_type',
    defaultMessage:
      'This format is not supported. Please use a JPEG, PNG or WebP picture.',
  },
  imageSize: {
    id: 'furstodon.stories.editor.image_size',
    defaultMessage: 'The picture can be at most {size} MB.',
  },
  forbidden: {
    id: 'furstodon.stories.editor.forbidden',
    defaultMessage: 'You cannot post stories.',
  },
  limit: {
    id: 'furstodon.stories.editor.limit',
    defaultMessage:
      'You have reached the daily limit. You can post again from {time}.',
  },
  limitUnknown: {
    id: 'furstodon.stories.editor.limit_unknown',
    defaultMessage: 'You have reached the daily limit.',
  },
  tagsRefused: {
    id: 'furstodon.stories.editor.tags_refused',
    defaultMessage: 'Not every tagged account can see this story.',
  },
  error: {
    id: 'furstodon.stories.error',
    defaultMessage: 'Something went wrong. Please try again.',
  },
  textColor: {
    id: 'furstodon.stories.editor.text_color',
    defaultMessage: 'Text colour',
  },
  background: {
    id: 'furstodon.stories.editor.background',
    defaultMessage: 'Background',
  },
  untag: {
    id: 'furstodon.stories.editor.untag',
    defaultMessage: 'Remove {name}',
  },
});

const VISIBILITIES: StoryVisibility[] = [
  'followers',
  'close_friends',
  'public',
];

const visibilityMessages = defineMessages({
  followers: {
    id: 'furstodon.stories.visibility.followers',
    defaultMessage: 'Followers',
  },
  close_friends: {
    id: 'furstodon.stories.visibility.close_friends',
    defaultMessage: 'Close friends',
  },
  public: {
    id: 'furstodon.stories.visibility.public',
    defaultMessage: 'Public: everyone on this server',
  },
});

interface FormState {
  kind: StoryKind | null;
  image: File | null;
  caption: string;
  description: string;
  overlayText: string;
  overlayColor: string;
  overlayPosition: number;
  from: string;
  to: string | null;
  angle: number;
  visibility: StoryVisibility;
  tags: ApiAccountJSON[];
}

const DEFAULT_BACKGROUND = BACKGROUNDS[0] ?? { from: '#333333', to: '#333333' };

const EMPTY_FORM: FormState = {
  kind: null,
  image: null,
  caption: '',
  description: '',
  overlayText: '',
  overlayColor: DEFAULT_TEXT_COLOR,
  overlayPosition: 50,
  from: DEFAULT_BACKGROUND.from,
  to: DEFAULT_BACKGROUND.to,
  angle: 135,
  visibility: 'followers',
  tags: [],
};

const toFormData = (form: FormState, kind: StoryKind) => {
  const data = new FormData();
  const append = (name: string, value: string) => {
    if (value.trim()) data.append(name, value.trim());
  };

  data.append('kind', kind);
  data.append('visibility', form.visibility);
  append('caption', form.caption);

  if (form.overlayText.trim()) {
    append('overlay_text', form.overlayText);
    data.append('overlay_text_color', form.overlayColor);
    data.append('overlay_position', String(form.overlayPosition));
  }
  if (kind === 'image' && form.image) {
    data.append('image', form.image);
    append('description', form.description);
  }
  if (kind === 'text') {
    data.append('background_color_from', form.from);
    if (form.to) {
      data.append('background_color_to', form.to);
      data.append('background_angle', String(form.angle));
    }
  }
  form.tags.forEach(({ id }) => {
    data.append('tag_account_ids[]', id);
  });

  return data;
};

const toContent = (form: FormState, kind: StoryKind): StoryContent => ({
  kind,
  caption: form.caption || null,
  description: form.description || null,
  overlay_text: form.overlayText || null,
  overlay_text_color: form.overlayColor,
  overlay_position: form.overlayPosition,
  background_color_from: form.from,
  background_color_to: form.to,
  background_angle: form.angle,
});

const Tag: React.FC<{
  account: ApiAccountJSON;
  onRemove: (id: string) => void;
}> = ({ account, onRemove }) => {
  const intl = useIntl();
  const handleClick = useCallback(() => {
    onRemove(account.id);
  }, [account.id, onRemove]);

  return (
    <li className={classes.tag}>
      @{account.acct}
      <IconButton size='xs' variant='ghost' icon={XIcon} onClick={handleClick}>
        {intl.formatMessage(messages.untag, { name: `@${account.acct}` })}
      </IconButton>
    </li>
  );
};

/** The preview; the text band can be dragged up and down on it */
const Preview: React.FC<{
  content: StoryContent;
  imageSrc: string | null;
  onMoveBand: (position: number) => void;
}> = ({ content, imageSrc, onMoveBand }) => {
  const bandRef = useRef<HTMLParagraphElement>(null);

  const handlePointerMove = useCallback(
    (e: React.PointerEvent<HTMLDivElement>) => {
      if (!e.currentTarget.hasPointerCapture(e.pointerId)) return;

      const frame = e.currentTarget.getBoundingClientRect();
      const band = bandRef.current?.offsetHeight ?? 0;
      const room = frame.height - band;
      if (room <= 0) return;

      const top = (e.clientY - frame.top - band / 2) / room;
      onMoveBand(Math.round(Math.min(Math.max(top, 0), 1) * 100));
    },
    [onMoveBand],
  );

  const handlePointerDown = useCallback(
    (e: React.PointerEvent<HTMLDivElement>) => {
      if (e.target === bandRef.current) {
        e.currentTarget.setPointerCapture(e.pointerId);
      }
    },
    [],
  );

  return (
    <div
      className={classes.preview}
      onPointerDown={handlePointerDown}
      onPointerMove={handlePointerMove}
    >
      <StoryCanvas story={content} imageSrc={imageSrc} bandRef={bandRef} />
    </div>
  );
};

export const StoryEditor: React.FC<{ multiColumn?: boolean }> = ({
  multiColumn,
}) => {
  const intl = useIntl();
  const history = useAppHistory();
  const dispatch = useAppDispatch();
  const own = useStoryTray()?.own;

  const [form, setForm] = useState<FormState>(EMPTY_FORM);
  const [imageSrc, setImageSrc] = useState<string | null>(null);
  const [imageError, setImageError] = useState<string | null>(null);
  const [error, setError] = useState<StoryError | null>(null);
  const [progress, setProgress] = useState<number | null>(null);
  const [nobodySees, setNobodySees] = useState(false);
  const requestRef = useRef<AbortController | null>(null);
  const postedRef = useRef(false);

  const { kind } = form;
  const sending = progress !== null;
  const dirty =
    !!form.image ||
    !!form.caption.trim() ||
    !!form.overlayText.trim() ||
    form.tags.length > 0;
  const complete =
    kind === 'image'
      ? !!form.image
      : kind === 'text' && !!(form.caption.trim() || form.overlayText.trim());

  useConfirmBeforePageClose(dirty);

  useEffect(() => {
    void loadStoryTray();
  }, []);

  useEffect(
    () => () => {
      requestRef.current?.abort();
    },
    [],
  );

  useEffect(
    () => () => {
      if (imageSrc) URL.revokeObjectURL(imageSrc);
    },
    [imageSrc],
  );

  const update = useCallback((changes: Partial<FormState>) => {
    setForm((prev) => ({ ...prev, ...changes }));
    setError(null);
    setNobodySees(false);
  }, []);

  const handleKind = useCallback(
    (e: React.MouseEvent<HTMLButtonElement>) => {
      update({ kind: e.currentTarget.value as StoryKind });
    },
    [update],
  );
  const handleImage = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      const file = e.target.files?.[0];
      // So that the same file can be picked again
      e.target.value = '';
      if (!file) return;

      if (!IMAGE_TYPES.includes(file.type)) {
        setImageError(intl.formatMessage(messages.imageType));
        return;
      }
      if (file.size >= furstodonStoriesMaxImageSize) {
        setImageError(
          intl.formatMessage(messages.imageSize, {
            size: Math.floor(furstodonStoriesMaxImageSize / (1024 * 1024)),
          }),
        );
        return;
      }

      setImageError(null);
      setImageSrc(URL.createObjectURL(file));
      update({ image: file });
    },
    [intl, update],
  );
  const handleCaption = useCallback(
    (caption: string) => {
      update({ caption });
    },
    [update],
  );
  const handleDescription = useCallback(
    (e: React.ChangeEvent<HTMLTextAreaElement>) => {
      update({ description: e.target.value });
    },
    [update],
  );
  const handleOverlayText = useCallback(
    (overlayText: string) => {
      update({ overlayText });
    },
    [update],
  );
  const handleOverlayColor = useCallback(
    (overlayColor: string) => {
      update({ overlayColor });
    },
    [update],
  );
  const handleMoveBand = useCallback(
    (overlayPosition: number) => {
      update({ overlayPosition });
    },
    [update],
  );
  const handlePosition = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      update({ overlayPosition: e.target.valueAsNumber });
    },
    [update],
  );
  const handleBackground = useCallback(
    (from: string, to: string | null) => {
      update({ from, to });
    },
    [update],
  );
  const handleGradient = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      const preset = BACKGROUNDS.find(({ from }) => from === form.from);
      update({
        to: e.target.checked ? (preset ?? DEFAULT_BACKGROUND).to : null,
      });
    },
    [form.from, update],
  );
  const handleAngle = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      update({ angle: e.target.valueAsNumber });
    },
    [update],
  );
  const handleVisibility = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      update({ visibility: e.target.value as StoryVisibility });
    },
    [update],
  );
  const handleTag = useCallback(
    (account: ApiAccountJSON) => {
      update({ tags: [...form.tags, account].slice(0, MAX_TAGS) });
    },
    [form.tags, update],
  );
  const handleUntag = useCallback(
    (id: string) => {
      update({ tags: form.tags.filter((account) => account.id !== id) });
    },
    [form.tags, update],
  );

  const post = useCallback(
    async (anyway: boolean) => {
      if (!kind || requestRef.current) return;

      const controller = new AbortController();
      requestRef.current = controller;
      setProgress(0);
      setError(null);
      setNobodySees(false);

      try {
        if (form.visibility === 'close_friends' && !anyway) {
          // When this fails, posting still tells what is wrong
          const summary = await apiGetCloseFriendsSummary().catch(() => null);
          if (controller.signal.aborted) return;
          if (summary?.following_count === 0) {
            setNobodySees(true);
            return;
          }
        }

        const { remaining } = await apiCreateStory(toFormData(form, kind), {
          signal: controller.signal,
          onProgress: setProgress,
        });

        postedRef.current = true;
        if (remaining !== null) {
          dispatch(
            showAlert({
              message: intl.formatMessage(messages.posted, {
                count: remaining,
              }),
            }),
          );
        }
        void loadStoryTray({ force: true });
        history.push('/home');
      } catch (err) {
        if (!controller.signal.aborted) setError(parseStoryError(err));
      } finally {
        if (requestRef.current === controller) {
          requestRef.current = null;
          setProgress(null);
        }
      }
    },
    [dispatch, form, history, intl, kind],
  );

  const handleSubmit = useCallback<React.SubmitEventHandler<HTMLFormElement>>(
    (e) => {
      e.preventDefault();
      void post(false);
    },
    [post],
  );
  const handlePostAnyway = useCallback(() => {
    void post(true);
  }, [post]);
  // Everything typed stays
  const handleCancel = useCallback(() => {
    requestRef.current?.abort();
    requestRef.current = null;
    setProgress(null);
  }, []);

  const promptMessage = useCallback(
    () => postedRef.current || intl.formatMessage(messages.leave),
    [intl],
  );

  const fieldError = (name: string) => {
    const message = error?.type === 'fields' ? error.fields[name] : undefined;
    return message ? ({ variant: 'error', message } as const) : undefined;
  };

  let generalError: string | null = null;
  if (error?.type === 'forbidden') {
    generalError = intl.formatMessage(messages.forbidden);
  } else if (error?.type === 'limit') {
    generalError = error.resetsAt
      ? intl.formatMessage(messages.limit, {
          time: intl.formatDate(error.resetsAt, {
            month: 'short',
            day: 'numeric',
            hour: '2-digit',
            minute: '2-digit',
          }),
        })
      : intl.formatMessage(messages.limitUnknown);
  } else if (error?.type === 'other') {
    generalError = intl.formatMessage(messages.error);
  } else if (error?.type === 'fields') {
    generalError = error.fields.tags
      ? intl.formatMessage(messages.tagsRefused)
      : Object.values(error.fields).join(' ');
  }

  const title = intl.formatMessage(messages.title);

  return (
    <Column bindToDocument={!multiColumn} label={title}>
      <ColumnHeader title={title} withBackButton='auto' />

      <div className='scrollable'>
        <form className={classes.form} onSubmit={handleSubmit}>
          <div className={classes.kinds}>
            <button
              type='button'
              value='image'
              className={classes.kind}
              aria-pressed={kind === 'image'}
              disabled={sending}
              onClick={handleKind}
            >
              <ImageIcon aria-hidden />
              <FormattedMessage
                id='furstodon.stories.editor.image'
                defaultMessage='Picture'
              />
            </button>
            <button
              type='button'
              value='text'
              className={classes.kind}
              aria-pressed={kind === 'text'}
              disabled={sending}
              onClick={handleKind}
            >
              <TextAaIcon aria-hidden />
              <FormattedMessage
                id='furstodon.stories.editor.text'
                defaultMessage='Text only'
              />
            </button>
          </div>

          {kind && (
            <fieldset className={classes.fields} disabled={sending}>
              {(kind === 'text' || imageSrc) && (
                <Preview
                  content={toContent(form, kind)}
                  imageSrc={imageSrc}
                  onMoveBand={handleMoveBand}
                />
              )}

              {kind === 'image' && (
                <>
                  <label className={classes.file}>
                    <FormattedMessage
                      id='furstodon.stories.editor.choose_image'
                      defaultMessage='Choose a picture'
                    />
                    <input
                      type='file'
                      accept={IMAGE_TYPES.join(',')}
                      onChange={handleImage}
                    />
                  </label>
                  {imageError && (
                    <p className={classes.error} role='alert'>
                      {imageError}
                    </p>
                  )}
                  {form.image && (
                    <TextAreaField
                      label={
                        <FormattedMessage
                          id='furstodon.stories.editor.description'
                          defaultMessage='Describe the picture for people who cannot see it (optional)'
                        />
                      }
                      rows={2}
                      maxLength={DESCRIPTION_MAX}
                      value={form.description}
                      status={fieldError('description')}
                      onChange={handleDescription}
                    />
                  )}
                </>
              )}

              {kind === 'text' && (
                <>
                  <p className={classes.label}>
                    {intl.formatMessage(messages.background)}
                  </p>
                  <BackgroundPicker
                    label={intl.formatMessage(messages.background)}
                    from={form.from}
                    to={form.to}
                    onChange={handleBackground}
                  />
                  <CheckboxField
                    label={
                      <FormattedMessage
                        id='furstodon.stories.editor.gradient'
                        defaultMessage='Fade between two colours'
                      />
                    }
                    checked={form.to !== null}
                    onChange={handleGradient}
                  />
                  {form.to !== null && (
                    <RangeInputField
                      label={
                        <FormattedMessage
                          id='furstodon.stories.editor.angle'
                          defaultMessage='Direction'
                        />
                      }
                      min={0}
                      max={359}
                      value={form.angle}
                      onChange={handleAngle}
                    />
                  )}
                </>
              )}

              <EmojiTextAreaField
                label={
                  <FormattedMessage
                    id='furstodon.stories.editor.caption'
                    defaultMessage='Text'
                  />
                }
                rows={3}
                maxLength={CAPTION_MAX}
                value={form.caption}
                status={fieldError('caption')}
                onChange={handleCaption}
              />

              <EmojiTextInputField
                label={
                  <FormattedMessage
                    id='furstodon.stories.editor.overlay'
                    defaultMessage='Text band (optional)'
                  />
                }
                hint={
                  <FormattedMessage
                    id='furstodon.stories.editor.overlay_hint'
                    defaultMessage='A short line across the story. Drag it on the preview to move it.'
                  />
                }
                maxLength={OVERLAY_MAX}
                value={form.overlayText}
                status={fieldError('overlay_text')}
                onChange={handleOverlayText}
              />
              {form.overlayText && (
                <>
                  <TextColorPicker
                    label={intl.formatMessage(messages.textColor)}
                    value={form.overlayColor}
                    onChange={handleOverlayColor}
                  />
                  <RangeInputField
                    label={
                      <FormattedMessage
                        id='furstodon.stories.editor.position'
                        defaultMessage='Height of the band'
                      />
                    }
                    min={0}
                    max={100}
                    value={form.overlayPosition}
                    onChange={handlePosition}
                  />
                </>
              )}

              <Fieldset
                legend={
                  <FormattedMessage
                    id='furstodon.stories.editor.visibility'
                    defaultMessage='Who can see it?'
                  />
                }
                status={fieldError('visibility')}
              >
                {VISIBILITIES.map((visibility) => (
                  <RadioButtonField
                    key={visibility}
                    value={visibility}
                    label={intl.formatMessage(visibilityMessages[visibility])}
                    hint={
                      visibility === 'public' &&
                      own?.can_post_public === false ? (
                        <FormattedMessage
                          id='furstodon.stories.editor.public_verified'
                          defaultMessage='Only verified accounts can post public stories.'
                        />
                      ) : undefined
                    }
                    disabled={
                      visibility === 'public' && own?.can_post_public === false
                    }
                    checked={form.visibility === visibility}
                    onChange={handleVisibility}
                  />
                ))}
              </Fieldset>
              {/* In a new tab, so that the unsent story stays */}
              <Link
                to='/stories/lists'
                target='_blank'
                className={classes.link}
              >
                <FormattedMessage
                  id='furstodon.stories.lists.manage'
                  defaultMessage='Close friends and hidden accounts'
                />
              </Link>

              {form.tags.length > 0 && (
                <ul className={classes.tags}>
                  {form.tags.map((account) => (
                    <Tag
                      key={account.id}
                      account={account}
                      onRemove={handleUntag}
                    />
                  ))}
                </ul>
              )}
              {form.tags.length < MAX_TAGS && (
                <AccountSearch
                  label={
                    <FormattedMessage
                      id='furstodon.stories.editor.tags'
                      defaultMessage='Tag people (at most {max})'
                      values={{ max: MAX_TAGS }}
                    />
                  }
                  search={apiSearchLocalAccounts}
                  onPick={handleTag}
                  excludedIds={[
                    ...(me ? [me] : []),
                    ...form.tags.map(({ id }) => id),
                  ]}
                />
              )}
            </fieldset>
          )}

          {generalError && (
            <p className={classes.error} role='alert'>
              {generalError}
            </p>
          )}

          {nobodySees && (
            <div className={classes.warning} role='alert'>
              <p>
                <FormattedMessage
                  id='furstodon.stories.editor.nobody'
                  defaultMessage='Nobody would see this story right now: none of your followers is on your close friends list.'
                />
              </p>
              <div className={classes.actions}>
                <Button as='link' to='/stories/lists' target='_blank'>
                  <FormattedMessage
                    id='furstodon.stories.editor.edit_list'
                    defaultMessage='Edit the list'
                  />
                </Button>
                <Button onClick={handlePostAnyway}>
                  <FormattedMessage
                    id='furstodon.stories.editor.post_anyway'
                    defaultMessage='Post anyway'
                  />
                </Button>
              </div>
            </div>
          )}

          {own?.can_post === false && (
            <p className={classes.error}>
              {intl.formatMessage(messages.forbidden)}
            </p>
          )}

          {kind && (
            <div className={classes.actions}>
              <Button
                type='submit'
                variant='solid'
                color='accent'
                disabled={!complete || sending || own?.can_post === false}
              >
                <FormattedMessage
                  id='furstodon.stories.editor.post'
                  defaultMessage='Post story'
                />
              </Button>
              {sending && (
                <>
                  <progress
                    max={1}
                    value={progress}
                    aria-label={intl.formatMessage(messages.title)}
                  />
                  <Button onClick={handleCancel}>
                    <FormattedMessage
                      id='furstodon.stories.cancel'
                      defaultMessage='Cancel'
                    />
                  </Button>
                </>
              )}
              {!sending && own && (
                <span className={classes.remaining}>
                  <FormattedMessage
                    id='furstodon.stories.editor.remaining'
                    defaultMessage='{count, plural, =0 {No more stories today} one {# more story today} other {# more stories today}}'
                    values={{ count: own.remaining }}
                  />
                </span>
              )}
            </div>
          )}
        </form>
      </div>

      <Prompt when={dirty} message={promptMessage} />

      <Helmet>
        <title>{title}</title>
        <meta name='robots' content='noindex' />
      </Helmet>
    </Column>
  );
};

// eslint-disable-next-line import/no-default-export
export default StoryEditor;
