import type { ComponentPropsWithoutRef, FC } from 'react';

import classNames from 'classnames';

import { AnimateEmojiProvider } from '../emoji/context';
import { EmojiHTML } from '../emoji/html';
import { NameTag } from '../name_tag';
import { Skeleton } from '../skeleton';
import { VerifiedBadge, hasVerifiedBadge } from '../verified_badge';

import type { DisplayNameProps } from './index';

export const DisplayNameWithoutDomain: FC<
  Omit<DisplayNameProps, 'variant'> & ComponentPropsWithoutRef<'span'>
> = ({ account, className, children, localDomain: _, ...props }) => {
  return (
    <AnimateEmojiProvider
      {...props}
      as='span'
      className={classNames('display-name', className)}
    >
      <bdi>
        {account &&
        (hasVerifiedBadge(account.badge_level) || account.name_tag) ? (
          // Furstodon: the badge and the name tag sit inside the name element,
          // so they stay on the name's line even where the name is a block
          // (e.g. compose header).
          <strong className='display-name__html display-name__html--verified'>
            <EmojiHTML
              className='display-name__text'
              htmlString={account.display_name_html}
              as='span'
              extraEmojis={account.emojis}
            />
            <VerifiedBadge level={account.badge_level} />
            <NameTag tag={account.name_tag} />
          </strong>
        ) : account ? (
          <EmojiHTML
            className='display-name__html'
            htmlString={account.display_name_html}
            as='strong'
            extraEmojis={account.emojis}
          />
        ) : (
          <strong className='display-name__html'>
            <Skeleton width='10ch' />
          </strong>
        )}
      </bdi>
      {children}
    </AnimateEmojiProvider>
  );
};
