// Furstodon: finds accounts to tag in a story or to put on a story list

import { useCallback, useEffect, useState } from 'react';

import { FormattedMessage } from 'react-intl';

import type { ApiAccountJSON } from 'flavours/glitch/api_types/accounts';
import { Avatar } from 'flavours/glitch/components/avatar';
import { TextInputField } from 'flavours/glitch/components/form_fields';

import classes from './account_search.module.scss';

const SEARCH_DELAY = 300;

const Result: React.FC<{
  account: ApiAccountJSON;
  disabled?: boolean;
  onPick: (account: ApiAccountJSON) => void;
}> = ({ account, disabled, onPick }) => {
  const handleClick = useCallback(() => {
    onPick(account);
  }, [account, onPick]);

  return (
    <li>
      <button
        type='button'
        className={classes.result}
        disabled={disabled}
        onClick={handleClick}
      >
        <Avatar account={account} size={32} />
        <span className={classes.name}>
          {account.display_name || account.username}
        </span>
        <span className={classes.handle}>@{account.acct}</span>
      </button>
    </li>
  );
};

export const AccountSearch: React.FC<{
  label: React.ReactNode;
  hint?: React.ReactNode;
  /** Must stay the same function between renders */
  search: (query: string, signal: AbortSignal) => Promise<ApiAccountJSON[]>;
  onPick: (account: ApiAccountJSON) => void;
  excludedIds: string[];
  disabled?: boolean;
  /** Whether there are results to show before anything is typed */
  searchEmpty?: boolean;
}> = ({
  label,
  hint,
  search,
  onPick,
  excludedIds,
  disabled,
  searchEmpty = false,
}) => {
  const [query, setQuery] = useState('');
  const [result, setResult] = useState<{
    query: string;
    accounts: ApiAccountJSON[];
  } | null>(null);

  const trimmed = query.trim();
  const active = searchEmpty || trimmed !== '';

  useEffect(() => {
    if (!active) return undefined;

    const controller = new AbortController();
    const timeout = setTimeout(
      () => {
        search(trimmed, controller.signal)
          .then((accounts) => {
            if (!controller.signal.aborted) {
              setResult({ query: trimmed, accounts });
            }
          })
          .catch(() => {
            if (!controller.signal.aborted) {
              setResult({ query: trimmed, accounts: [] });
            }
          });
      },
      trimmed ? SEARCH_DELAY : 0,
    );

    return () => {
      clearTimeout(timeout);
      controller.abort();
    };
  }, [active, trimmed, search]);

  const handleChange = useCallback((e: React.ChangeEvent<HTMLInputElement>) => {
    setQuery(e.target.value);
  }, []);

  const handlePick = useCallback(
    (account: ApiAccountJSON) => {
      setQuery('');
      onPick(account);
    },
    [onPick],
  );

  // Enter must not send the form around the field
  const handleKeyDown = useCallback((e: React.KeyboardEvent) => {
    if (e.key === 'Enter') e.preventDefault();
  }, []);

  const accounts =
    result?.accounts.filter(({ id }) => !excludedIds.includes(id)) ?? [];

  return (
    <div className={classes.search}>
      <TextInputField
        label={label}
        hint={hint}
        value={query}
        onChange={handleChange}
        onKeyDown={handleKeyDown}
        disabled={disabled}
        autoComplete='off'
      />
      {active && accounts.length > 0 && (
        <ul className={classes.results}>
          {accounts.map((account) => (
            <Result
              key={account.id}
              account={account}
              disabled={disabled}
              onPick={handlePick}
            />
          ))}
        </ul>
      )}
      {active && result?.query === trimmed && accounts.length === 0 && (
        <p className={classes.empty} role='status'>
          <FormattedMessage
            id='furstodon.stories.search.empty'
            defaultMessage='No accounts found.'
          />
        </p>
      )}
    </div>
  );
};
