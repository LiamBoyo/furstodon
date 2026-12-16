// Furstodon: /stories/lists, the two private lists of the current user:
// close friends, and accounts that never see their stories

import { useCallback, useEffect, useState } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import { Helmet } from '@unhead/react/helmet';
import { isAxiosError } from 'axios';

import {
  apiAddToStoryList,
  apiGetCloseFriendCandidates,
  apiGetStoryList,
  apiRemoveFromStoryList,
  apiSearchLocalAccounts,
} from 'flavours/glitch/api/stories';
import type { ApiAccountJSON } from 'flavours/glitch/api_types/accounts';
import type {
  ApiStoryListEntryJSON,
  ApiStoryListJSON,
  StoryListType,
} from 'flavours/glitch/api_types/stories';
import { Avatar } from 'flavours/glitch/components/avatar';
import { Button } from 'flavours/glitch/components/button';
import { Column } from 'flavours/glitch/components/column';
import { ColumnHeader } from 'flavours/glitch/components/column_header';
import { LoadingIndicator } from 'flavours/glitch/components/loading_indicator';
import { me } from 'flavours/glitch/initial_state';

import { AccountSearch } from '../account_search';

import classes from './styles.module.scss';

const messages = defineMessages({
  title: { id: 'furstodon.stories.lists', defaultMessage: 'Story lists' },
  close_friends: {
    id: 'furstodon.stories.visibility.close_friends',
    defaultMessage: 'Close friends',
  },
  hidden: {
    id: 'furstodon.stories.lists.hidden',
    defaultMessage: 'Hidden from',
  },
  error: {
    id: 'furstodon.stories.error',
    defaultMessage: 'Something went wrong. Please try again.',
  },
});

const LISTS: StoryListType[] = ['close_friends', 'hidden'];

const Entry: React.FC<{
  entry: ApiStoryListEntryJSON;
  list: StoryListType;
  disabled: boolean;
  onRemove: (id: string) => void;
}> = ({ entry: { account, following }, list, disabled, onRemove }) => {
  const handleRemove = useCallback(() => {
    onRemove(account.id);
  }, [account.id, onRemove]);

  return (
    <li className={classes.entry}>
      <Link to={`/@${account.acct}`} className={classes.account}>
        <Avatar account={account} size={36} />
        <span>{account.display_name || account.username}</span>
      </Link>
      {list === 'close_friends' && !following && (
        <span className={classes.unfollowed}>
          <FormattedMessage
            id='furstodon.stories.lists.unfollowed'
            defaultMessage='No longer follows you'
          />
        </span>
      )}
      <Button size='sm' disabled={disabled} onClick={handleRemove}>
        <FormattedMessage
          id='furstodon.stories.lists.remove'
          defaultMessage='Remove'
        />
      </Button>
    </li>
  );
};

const AudienceList: React.FC<{ list: StoryListType }> = ({ list }) => {
  const intl = useIntl();
  const [data, setData] = useState<ApiStoryListJSON | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let ignore = false;

    apiGetStoryList(list)
      .then((result) => {
        if (!ignore) setData(result);
      })
      .catch(() => {
        if (!ignore) setError(intl.formatMessage(messages.error));
      });

    return () => {
      ignore = true;
    };
  }, [list, intl]);

  const handleError = useCallback(
    (err: unknown) => {
      const message =
        isAxiosError<{ error?: string } | undefined>(err) &&
        err.response?.status === 422
          ? err.response.data?.error
          : undefined;
      setError(message ?? intl.formatMessage(messages.error));
    },
    [intl],
  );

  const handleAdd = useCallback(
    (account: ApiAccountJSON) => {
      setBusy(true);
      setError(null);
      apiAddToStoryList(list, account.id)
        .then((entry) => {
          setData(
            (prev) =>
              prev && {
                ...prev,
                accounts: [
                  entry,
                  ...prev.accounts.filter((e) => e.account.id !== account.id),
                ],
              },
          );
        })
        .catch(handleError)
        .finally(() => {
          setBusy(false);
        });
    },
    [list, handleError],
  );

  const handleRemove = useCallback(
    (id: string) => {
      setBusy(true);
      setError(null);
      apiRemoveFromStoryList(list, id)
        .then(() => {
          setData(
            (prev) =>
              prev && {
                ...prev,
                accounts: prev.accounts.filter((e) => e.account.id !== id),
              },
          );
        })
        .catch(handleError)
        .finally(() => {
          setBusy(false);
        });
    },
    [list, handleError],
  );

  return (
    <>
      <p className={classes.hint}>
        {list === 'close_friends' ? (
          <FormattedMessage
            id='furstodon.stories.lists.close_friends_hint'
            defaultMessage='They see the stories you post for close friends, as long as they follow you.'
          />
        ) : (
          <FormattedMessage
            id='furstodon.stories.lists.hidden_hint'
            defaultMessage='They never see any of your stories. Adding someone here also takes them off your close friends list.'
          />
        )}{' '}
        <FormattedMessage
          id='furstodon.stories.lists.private'
          defaultMessage='Nobody is told about being on this list.'
        />
      </p>

      {error && (
        <p className={classes.error} role='alert'>
          {error}
        </p>
      )}

      {!data && !error && <LoadingIndicator />}

      {data && (
        <>
          {data.accounts.length < data.limit && (
            <AccountSearch
              label={
                list === 'close_friends' ? (
                  <FormattedMessage
                    id='furstodon.stories.lists.search_followers'
                    defaultMessage='Add from your followers'
                  />
                ) : (
                  <FormattedMessage
                    id='furstodon.stories.lists.search_accounts'
                    defaultMessage='Add someone from this server'
                  />
                )
              }
              search={
                list === 'close_friends'
                  ? apiGetCloseFriendCandidates
                  : apiSearchLocalAccounts
              }
              searchEmpty={list === 'close_friends'}
              disabled={busy}
              onPick={handleAdd}
              excludedIds={[
                ...(me ? [me] : []),
                ...data.accounts.map(({ account }) => account.id),
              ]}
            />
          )}

          <p className={classes.count}>
            {data.accounts.length} / {data.limit}
          </p>
          <ul className={classes.entries}>
            {data.accounts.map((entry) => (
              <Entry
                key={entry.account.id}
                entry={entry}
                list={list}
                disabled={busy}
                onRemove={handleRemove}
              />
            ))}
          </ul>
        </>
      )}
    </>
  );
};

export const StoryLists: React.FC<{ multiColumn?: boolean }> = ({
  multiColumn,
}) => {
  const intl = useIntl();
  const [list, setList] = useState<StoryListType>('close_friends');

  const handleClick = useCallback((e: React.MouseEvent<HTMLButtonElement>) => {
    setList(e.currentTarget.value as StoryListType);
  }, []);

  const title = intl.formatMessage(messages.title);

  return (
    <Column bindToDocument={!multiColumn} label={title}>
      <ColumnHeader title={title} withBackButton='auto' />

      <div className='scrollable'>
        <div className={classes.page}>
          <div className={classes.tabs} role='group' aria-label={title}>
            {LISTS.map((value) => (
              <button
                key={value}
                type='button'
                value={value}
                className={classes.tab}
                aria-pressed={list === value}
                onClick={handleClick}
              >
                {intl.formatMessage(messages[value])}
              </button>
            ))}
          </div>
          <AudienceList key={list} list={list} />
        </div>
      </div>

      <Helmet>
        <title>{title}</title>
        <meta name='robots' content='noindex' />
      </Helmet>
    </Column>
  );
};

// eslint-disable-next-line import/no-default-export
export default StoryLists;
