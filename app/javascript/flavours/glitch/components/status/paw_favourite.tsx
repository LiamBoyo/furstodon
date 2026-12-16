// Furstodon: a paw print in place of the favourite icon, behind
// FURSTODON_PAW_FAVOURITE_ENABLED. Purely visual: the favourite API and
// ActivityPub Like stay the same. Upstream files pick between the paw and
// their own value with pawOr(), so each of them changes by a line or two.

import { defineMessages } from 'react-intl';

import classNames from 'classnames';

import { PawPrintIcon } from '@phosphor-icons/react';

import { furstodonPawFavouriteEnabled } from '@/flavours/glitch/initial_state';

import type { IconProp } from '../icon';
import { iconWeight } from '../icon';

import classes from './paw_favourite.module.scss';

/** The paw value when the switch is on, the upstream value otherwise. */
export function pawOr<T>(paw: T, upstream: T): T {
  return furstodonPawFavouriteEnabled ? paw : upstream;
}

export const PawFavouriteIcon = iconWeight(PawPrintIcon, 'regular');
export const PawFavouriteActiveIcon = iconWeight(PawPrintIcon, 'fill');

const pawPopIcon = (weight: 'regular' | 'fill'): IconProp => {
  const PawPopIcon: IconProp = ({ className, ...props }) => (
    <PawPrintIcon
      {...props}
      className={classNames(className, classes.pawPop)}
      weight={weight}
    />
  );
  return PawPopIcon;
};

/** For the action bar: pops when liked, instead of the heart burst. */
export const PawFavouritePopIcon = pawPopIcon('regular');
export const PawFavouritePopActiveIcon = pawPopIcon('fill');

/**
 * Class for the legacy IconButton favourite buttons: the star-icon colours
 * plus paw-icon, which swaps the spin for the pop. Upstream sets no class
 * since 5.0.2.
 */
export const favouriteButtonClassName = pawOr('star-icon paw-icon', undefined);

export const pawLikeMessages = defineMessages({
  like: { id: 'furstodon.paw_favourite.like', defaultMessage: 'Paw' },
  removeLike: {
    id: 'furstodon.paw_favourite.remove',
    defaultMessage: 'Remove paw',
  },
});

export const pawNotificationMessages = defineMessages({
  like: {
    id: 'furstodon.paw_favourite.notification',
    defaultMessage: '{name} pawed your post',
  },
  likeByMultiple: {
    id: 'furstodon.paw_favourite.notification.name_and_others_with_link',
    defaultMessage:
      '{name} and <a>{count, plural, one {# other} other {# others}}</a> pawed your post',
  },
  messageLike: {
    id: 'furstodon.paw_favourite.notification_message',
    defaultMessage: '{name} pawed your message',
  },
  messageLikeByMultiple: {
    id: 'furstodon.paw_favourite.notification_message.name_and_others_with_link',
    defaultMessage:
      '{name} and <a>{count, plural, one {# other} other {# others}}</a> pawed your message',
  },
});
