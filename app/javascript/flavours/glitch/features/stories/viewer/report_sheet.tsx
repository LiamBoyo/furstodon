// Furstodon: reports a story to the moderators of this server

import { useCallback, useEffect, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { isAxiosError } from 'axios';

import { fetchServer } from 'flavours/glitch/actions/server';
import { apiReportStory } from 'flavours/glitch/api/stories';
import type { StoryReportCategory } from 'flavours/glitch/api_types/stories';
import { Button } from 'flavours/glitch/components/button';
import {
  CheckboxField,
  Fieldset,
  RadioButtonField,
  TextAreaField,
} from 'flavours/glitch/components/form_fields';
import { useAppDispatch, useAppSelector } from 'flavours/glitch/store';

import { StorySheet } from './sheet';
import classes from './styles.module.scss';

const COMMENT_MAX = 1000;

const messages = defineMessages({
  spam: { id: 'report.reasons.spam', defaultMessage: "It's spam" },
  legal: {
    id: 'furstodon.stories.report.legal',
    defaultMessage: 'It is illegal',
  },
  violation: {
    id: 'report.reasons.violation',
    defaultMessage: 'It violates server rules',
  },
  other: {
    id: 'report.reasons.other',
    defaultMessage: "It's something else",
  },
  limit: {
    id: 'furstodon.stories.report.limit',
    defaultMessage: 'You have sent many reports. Please try again later.',
  },
  error: {
    id: 'furstodon.stories.error',
    defaultMessage: 'Something went wrong. Please try again.',
  },
});

const CATEGORIES: StoryReportCategory[] = [
  'spam',
  'violation',
  'legal',
  'other',
];

export const ReportSheet: React.FC<{ id: string; onClose: () => void }> = ({
  id,
  onClose,
}) => {
  const intl = useIntl();
  const dispatch = useAppDispatch();
  const rules = useAppSelector((state) => state.server.server.item?.rules);
  const [category, setCategory] = useState<StoryReportCategory | null>(null);
  const [ruleIds, setRuleIds] = useState<string[]>([]);
  const [comment, setComment] = useState('');
  const [state, setState] = useState<'idle' | 'busy' | 'sent'>('idle');
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!rules) void dispatch(fetchServer());
  }, [rules, dispatch]);

  const handleCategory = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      setCategory(e.target.value as StoryReportCategory);
    },
    [],
  );

  const handleRule = useCallback((e: React.ChangeEvent<HTMLInputElement>) => {
    const { value, checked } = e.target;
    setRuleIds((ids) =>
      checked ? [...ids, value] : ids.filter((ruleId) => ruleId !== value),
    );
  }, []);

  const handleComment = useCallback(
    (e: React.ChangeEvent<HTMLTextAreaElement>) => {
      setComment(e.target.value);
    },
    [],
  );

  const handleSubmit = useCallback<React.SubmitEventHandler<HTMLFormElement>>(
    (e) => {
      e.preventDefault();
      if (!category) return;

      setState('busy');
      setError(null);
      apiReportStory(id, {
        category,
        comment: comment.trim(),
        ...(category === 'violation' ? { rule_ids: ruleIds } : {}),
      })
        .then(() => {
          setState('sent');
        })
        .catch((err: unknown) => {
          setState('idle');
          setError(
            intl.formatMessage(
              isAxiosError(err) && err.response?.status === 429
                ? messages.limit
                : messages.error,
            ),
          );
        });
    },
    [id, category, comment, ruleIds, intl],
  );

  return (
    <StorySheet
      title={
        <FormattedMessage
          id='furstodon.stories.report'
          defaultMessage='Report story'
        />
      }
      onClose={onClose}
    >
      {state === 'sent' ? (
        <p role='status'>
          <FormattedMessage
            id='furstodon.stories.report.sent'
            defaultMessage='Thank you. The moderators of this server will look at it. The author is not told who reported the story.'
          />
        </p>
      ) : (
        <form className={classes.sheetForm} onSubmit={handleSubmit}>
          <Fieldset
            legend={
              <FormattedMessage
                id='furstodon.stories.report.reason'
                defaultMessage='What is wrong with it?'
              />
            }
          >
            {CATEGORIES.map((value) => (
              <RadioButtonField
                key={value}
                value={value}
                label={intl.formatMessage(messages[value as 'spam'])}
                checked={category === value}
                onChange={handleCategory}
              />
            ))}
          </Fieldset>

          {category === 'violation' && !!rules?.length && (
            <Fieldset
              legend={
                <FormattedMessage
                  id='report.rules.title'
                  defaultMessage='Which rules are being violated?'
                />
              }
            >
              {rules.map((rule) => (
                <CheckboxField
                  key={rule.id}
                  value={rule.id}
                  label={rule.translations?.[intl.locale]?.text ?? rule.text}
                  checked={ruleIds.includes(rule.id)}
                  onChange={handleRule}
                />
              ))}
            </Fieldset>
          )}

          <TextAreaField
            label={
              <FormattedMessage
                id='furstodon.stories.report.comment'
                defaultMessage='Anything else we should know? (optional)'
              />
            }
            rows={3}
            maxLength={COMMENT_MAX}
            value={comment}
            onChange={handleComment}
          />

          {error && (
            <p className={classes.sheetError} role='alert'>
              {error}
            </p>
          )}

          <Button
            type='submit'
            variant='solid'
            color='accent'
            disabled={!category}
            loading={state === 'busy'}
          >
            <FormattedMessage
              id='report.submit'
              defaultMessage='Submit report'
            />
          </Button>
        </form>
      )}
    </StorySheet>
  );
};
