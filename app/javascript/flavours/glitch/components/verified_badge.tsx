// Furstodon: local verification badge (blue = user, gold = organization).
// Images live in public/furstodon/ so no upstream asset is touched.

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

const IMAGES: Record<'user' | 'organization', string> = {
  user: '/furstodon/verified_user.png',
  organization: '/furstodon/verified_org.png',
};

export const hasVerifiedBadge = (
  level: ApiBadgeLevel | undefined,
): level is 'user' | 'organization' =>
  level === 'user' || level === 'organization';

export const VerifiedBadge: FC<{ level?: ApiBadgeLevel }> = ({ level }) => {
  const intl = useIntl();

  if (!hasVerifiedBadge(level)) return null;

  const label = intl.formatMessage(messages[level]);

  return (
    <img
      className={`verified-badge verified-badge--${level}`}
      src={IMAGES[level]}
      alt={label}
      aria-label={label}
      title={label}
      width={18}
      height={18}
      draggable={false}
    />
  );
};
