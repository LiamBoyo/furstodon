// Furstodon: local verification badge (blue = user, yellow = organization)

import type { FC } from 'react';

import { defineMessages, useIntl } from 'react-intl';

import type { ApiBadgeLevel } from 'flavours/glitch/api_types/accounts';

const messages = defineMessages({
  user: { id: 'account.verified_badge.user', defaultMessage: 'Verified user' },
  organization: {
    id: 'account.verified_badge.organization',
    defaultMessage: 'Verified organization',
  },
});

export const VerifiedBadge: FC<{ level?: ApiBadgeLevel }> = ({ level }) => {
  const intl = useIntl();

  if (level !== 'user' && level !== 'organization') return null;

  const label = intl.formatMessage(messages[level]);

  return (
    <span
      className={`verified-badge verified-badge--${level}`}
      role='img'
      aria-label={label}
      title={label}
    >
      <svg viewBox='0 0 24 24' width='1em' height='1em' aria-hidden='true'>
        <circle cx='12' cy='12' r='11' fill='currentColor' />
        <path
          d='M7 12.5l3.2 3.2L17 9'
          fill='none'
          stroke='#fff'
          strokeWidth='2.4'
          strokeLinecap='round'
          strokeLinejoin='round'
        />
      </svg>
    </span>
  );
};
