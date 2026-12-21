// Furstodon: "Show in my name" next to the "interested" / "going" buttons of
// an event page. Only offered once the event is marked, as the server only
// accepts a tag from a marked event.

import { useCallback, useState } from 'react';

import { FormattedMessage } from 'react-intl';

import { fetchAccount } from 'flavours/glitch/actions/accounts';
import { apiGetLocalEvent } from 'flavours/glitch/api/local_events';
import {
  apiClearNameTag,
  nameTagErrorMessage,
  apiSetEventNameTag,
} from 'flavours/glitch/api/name_tags';
import type { ApiLocalEventJSON } from 'flavours/glitch/api_types/local_events';
import { Button } from 'flavours/glitch/components/button';
import { nameTagLabel } from 'flavours/glitch/components/name_tag';
import { useIdentity } from 'flavours/glitch/identity_context';
import { furstodonNameTagsEnabled } from 'flavours/glitch/initial_state';
import { useAppDispatch } from 'flavours/glitch/store';

export const NameTagButton: React.FC<{
  event: ApiLocalEventJSON;
  onUpdated: (event: ApiLocalEventJSON) => void;
}> = ({ event, onUpdated }) => {
  const dispatch = useAppDispatch();
  const { accountId } = useIdentity();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);

  const shown = event.in_my_name_tag === true;

  const handleClick = useCallback(() => {
    setBusy(true);
    setError(null);
    setFailed(false);

    const request = shown ? apiClearNameTag() : apiSetEventNameTag(event.id);

    request
      .then(() => apiGetLocalEvent(event.slug))
      .then((updated) => {
        // The own name is shown from the account in the store
        if (accountId) dispatch(fetchAccount(accountId));
        onUpdated(updated);
      })
      .catch((e: unknown) => {
        setError(nameTagErrorMessage(e));
        setFailed(true);
      })
      .finally(() => {
        setBusy(false);
      });
  }, [shown, event.id, event.slug, accountId, dispatch, onUpdated]);

  if (
    !furstodonNameTagsEnabled ||
    event.ended ||
    !event.participation ||
    event.name_tag_text === undefined
  ) {
    return null;
  }

  const text = event.name_tag_text;

  return (
    <div className='local-event__name-tag'>
      <Button
        variant={shown ? 'solid' : 'tonal'}
        color={shown ? 'accent' : 'neutral'}
        aria-pressed={shown}
        disabled={busy || (!shown && !text)}
        onClick={handleClick}
      >
        {shown ? (
          <FormattedMessage
            id='local_events.name_tag.remove'
            defaultMessage='Remove from my name'
          />
        ) : (
          <FormattedMessage
            id='local_events.name_tag.show'
            defaultMessage='Show in my name'
          />
        )}
      </Button>

      {text ? (
        <span className='local-event__name-tag-preview' aria-hidden>
          {nameTagLabel(text)}
        </span>
      ) : (
        <p className='local-event__name-tag-hint'>
          <FormattedMessage
            id='local_events.name_tag.no_short_tag'
            defaultMessage='The organizer of this private event has not set a short name, so it cannot be shown in your name. You can add your own text when editing your profile.'
          />
        </p>
      )}

      {failed && (
        <p className='local-event__name-tag-hint' role='alert'>
          {error ?? (
            <FormattedMessage
              id='local_events.name_tag.error'
              defaultMessage='The name tag could not be changed.'
            />
          )}
        </p>
      )}
    </div>
  );
};
