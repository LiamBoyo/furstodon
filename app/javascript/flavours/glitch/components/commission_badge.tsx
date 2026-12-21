// Furstodon: commission status in the profile header ("Commissions: open").
// Only accounts of this server have one; it never federates and is not shown
// in timelines. With a note or a link, the badge is a button that opens a
// popover on click (also usable with the keyboard and on touch screens).
// The link shows its own address, so readers see where it leads.

import { useCallback, useId, useState } from 'react';
import type { FC } from 'react';

import { defineMessages, useIntl } from 'react-intl';
import type { MessageDescriptor } from 'react-intl';

import classNames from 'classnames';

import type { ApiCommissionJSON } from 'flavours/glitch/api_types/accounts';

import { Popover } from './popover';

const messages = defineMessages({
  open: { id: 'commission.badge.open', defaultMessage: 'Commissions: open' },
  closed: {
    id: 'commission.badge.closed',
    defaultMessage: 'Commissions: closed',
  },
});

const SAFE_URL = /^https?:\/\//i;

/** The link when it may be used as a link target (http or https) */
export const safeCommissionUrl = (url: string | null | undefined) =>
  url && SAFE_URL.test(url) ? url : null;

export const CommissionBadge: FC<{
  commission?: ApiCommissionJSON | null;
}> = ({ commission }) => {
  const intl = useIntl();
  const accessibilityId = useId();
  const [open, setOpen] = useState(false);
  const [triggerElement, setTriggerElement] =
    useState<HTMLButtonElement | null>(null);

  const handleToggle = useCallback(() => {
    setOpen((prev) => !prev);
  }, []);

  const handleClose = useCallback(() => {
    setOpen(false);
  }, []);

  // A status this version does not know (e.g. from a newer server) is left out
  const message = commission
    ? (messages as Record<string, MessageDescriptor | undefined>)[
        commission.status
      ]
    : undefined;

  if (!commission || !message) {
    return null;
  }

  const label = intl.formatMessage(message);
  const className = classNames(
    'commission-badge',
    `commission-badge--${commission.status}`,
  );
  const url = safeCommissionUrl(commission.url);

  if (!commission.note && !url) {
    return <span className={className}>{label}</span>;
  }

  return (
    <>
      <button
        type='button'
        ref={setTriggerElement}
        className={className}
        onClick={handleToggle}
        aria-expanded={open}
        aria-controls={accessibilityId}
      >
        {label}
      </button>

      <Popover
        isOpen={open}
        reference={triggerElement}
        onClose={handleClose}
        offset={5}
      >
        {({ props }) => (
          <div
            {...props}
            role='region'
            id={accessibilityId}
            aria-label={label}
            className='dropdown-animation commission-badge__popover'
          >
            {commission.note && (
              <p className='commission-badge__note'>{commission.note}</p>
            )}
            {url && (
              <a
                href={url}
                target='_blank'
                rel='noopener nofollow ugc'
                className='commission-badge__link'
              >
                {url}
              </a>
            )}
          </div>
        )}
      </Popover>
    </>
  );
};
