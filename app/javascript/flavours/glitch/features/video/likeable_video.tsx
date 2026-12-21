// Furstodon: the video player with double tap to like, for places that only
// know the post's id (FURSTODON_DOUBLE_TAP_LIKE_ENABLED).

import { useDoubleTapLike } from '@/flavours/glitch/components/double_tap_like';

import { Video } from './index';

export const LikeableVideo: React.FC<
  Omit<React.ComponentProps<typeof Video>, 'doubleTapLike'> & {
    statusId?: string;
  }
> = ({ statusId, ...props }) => (
  <Video {...props} doubleTapLike={useDoubleTapLike(statusId)} />
);
