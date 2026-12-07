// Furstodon: local name tag after a display name ("🔜 MFF"). Only accounts
// of this server have one; it never federates.
//
// A tag taken from a public event links to the event. Display names in
// timelines usually sit inside a link to the profile and inside a clickable
// post, and links cannot be nested, so there the tag is a
// <span role="link">. It handles clicks and Enter with native listeners:
// they run before the post's own native keyboard shortcuts (Enter opens the
// post) and, by stopping propagation, before any React handler of the
// profile link or the post. Where the tag is not inside a link (profile
// header) it is a real <Link>.

import { useEffect, useRef } from 'react';
import type { FC } from 'react';

import { defineMessages, useIntl } from 'react-intl';

import { Link } from 'react-router-dom';

import type { ApiNameTagJSON } from 'flavours/glitch/api_types/accounts';
import { eventPath } from 'flavours/glitch/features/local_events/utils';

import { useAppHistory } from './router';

export const NAME_TAG_PREFIX = '\u{1F51C}';

const messages = defineMessages({
  openEvent: { id: 'name_tag.open_event', defaultMessage: 'Open event' },
});

export const nameTagLabel = (text: string) => `${NAME_TAG_PREFIX} ${text}`;

const InlineEventNameTag: FC<{ label: string; path: string }> = ({
  label,
  path,
}) => {
  const intl = useIntl();
  const history = useAppHistory();
  const ref = useRef<HTMLSpanElement>(null);

  useEffect(() => {
    const element = ref.current;
    if (!element) return;

    const open = (event: Event, inNewTab: boolean) => {
      // Neither the profile link nor the post behind the tag may react
      event.preventDefault();
      event.stopPropagation();

      if (inNewTab) {
        window.open(path, '_blank', 'noopener');
        // eslint-disable-next-line @typescript-eslint/no-unnecessary-condition -- history is undefined outside a router context
      } else if (history) {
        history.push(path);
      } else {
        window.location.assign(path);
      }
    };

    const handleClick = (event: MouseEvent) => {
      if (event.button !== 0) return;
      open(event, event.ctrlKey || event.metaKey);
    };

    const handleAuxClick = (event: MouseEvent) => {
      if (event.button === 1) open(event, true);
    };

    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Enter') open(event, false);
    };

    element.addEventListener('click', handleClick);
    element.addEventListener('auxclick', handleAuxClick);
    element.addEventListener('keydown', handleKeyDown);

    return () => {
      element.removeEventListener('click', handleClick);
      element.removeEventListener('auxclick', handleAuxClick);
      element.removeEventListener('keydown', handleKeyDown);
    };
  }, [history, path]);

  return (
    <span
      ref={ref}
      role='link'
      tabIndex={0}
      className='name-tag name-tag--link'
      title={intl.formatMessage(messages.openEvent)}
    >
      {label}
    </span>
  );
};

export const NameTag: FC<{
  tag: ApiNameTagJSON | null | undefined;
  /** Render a real link; only where the tag is not inside another link */
  asLink?: boolean;
}> = ({ tag, asLink = false }) => {
  if (!tag?.text) return null;

  const label = nameTagLabel(tag.text);

  if (!tag.event_slug) {
    return <span className='name-tag'>{label}</span>;
  }

  const path = eventPath(tag.event_slug);

  if (asLink) {
    return (
      <Link to={path} className='name-tag name-tag--link'>
        {label}
      </Link>
    );
  }

  return <InlineEventNameTag label={label} path={path} />;
};
