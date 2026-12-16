// Furstodon: a panel over the stories viewer. Playback waits while it is
// open, and the keyboard stays inside it.

import { useCallback, useEffect, useId, useRef } from 'react';

import { defineMessages, useIntl } from 'react-intl';

import { XIcon } from '@phosphor-icons/react';

import { IconButton } from 'flavours/glitch/components/button';

import { trapFocus } from './focus_trap';
import classes from './styles.module.scss';

const messages = defineMessages({
  close: { id: 'lightbox.close', defaultMessage: 'Close' },
});

export const StorySheet: React.FC<{
  title: React.ReactNode;
  onClose: () => void;
  children: React.ReactNode;
}> = ({ title, onClose, children }) => {
  const intl = useIntl();
  const titleId = useId();
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const opener = document.activeElement;
    ref.current?.focus();

    return () => {
      if (opener instanceof HTMLElement && opener.isConnected) opener.focus();
    };
  }, []);

  const handleKeyDown = useCallback(
    (e: React.KeyboardEvent<HTMLDivElement>) => {
      // The viewer's own keys must not work underneath
      e.stopPropagation();
      if (e.key === 'Escape') {
        e.preventDefault();
        onClose();
      } else {
        trapFocus(e);
      }
    },
    [onClose],
  );

  return (
    <div className={classes.sheetBackdrop}>
      {/* eslint-disable-next-line jsx-a11y/no-noninteractive-element-interactions */}
      <div
        ref={ref}
        className={classes.sheet}
        role='dialog'
        aria-modal='true'
        aria-labelledby={titleId}
        tabIndex={-1}
        onKeyDown={handleKeyDown}
      >
        <div className={classes.sheetHeader}>
          <h2 id={titleId}>{title}</h2>
          <IconButton size='sm' variant='ghost' icon={XIcon} onClick={onClose}>
            {intl.formatMessage(messages.close)}
          </IconButton>
        </div>
        {children}
      </div>
    </div>
  );
};
