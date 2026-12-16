// Furstodon: who has seen the current user's own story

import { useEffect, useState } from 'react';

import { FormattedMessage } from 'react-intl';

import { Link } from 'react-router-dom';

import { apiGetStoryViewers } from 'flavours/glitch/api/stories';
import type { ApiStoryViewersJSON } from 'flavours/glitch/api_types/stories';
import { Avatar } from 'flavours/glitch/components/avatar';
import { LoadingIndicator } from 'flavours/glitch/components/loading_indicator';

import { StorySheet } from './sheet';
import classes from './styles.module.scss';

export const ViewersSheet: React.FC<{ id: string; onClose: () => void }> = ({
  id,
  onClose,
}) => {
  const [viewers, setViewers] = useState<ApiStoryViewersJSON | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    let ignore = false;

    apiGetStoryViewers(id)
      .then((result) => {
        if (!ignore) setViewers(result);
      })
      .catch(() => {
        if (!ignore) setFailed(true);
      });

    return () => {
      ignore = true;
    };
  }, [id]);

  return (
    <StorySheet
      title={
        <FormattedMessage
          id='furstodon.stories.viewers'
          defaultMessage='Seen by'
        />
      }
      onClose={onClose}
    >
      {failed && (
        <p role='alert'>
          <FormattedMessage
            id='furstodon.stories.error'
            defaultMessage='Something went wrong. Please try again.'
          />
        </p>
      )}
      {!failed && !viewers && <LoadingIndicator />}
      {viewers && (
        <>
          <p>
            <FormattedMessage
              id='furstodon.stories.views'
              defaultMessage='{count, plural, =0 {Nobody has seen it yet} one {# person} other {# people}}'
              values={{ count: viewers.count }}
            />
          </p>
          <ul className={classes.viewers}>
            {viewers.accounts.map((account) => (
              <li key={account.id}>
                <Link to={`/@${account.acct}`}>
                  <Avatar account={account} size={36} />
                  <span>{account.display_name || account.username}</span>
                </Link>
              </li>
            ))}
          </ul>
        </>
      )}
    </StorySheet>
  );
};
