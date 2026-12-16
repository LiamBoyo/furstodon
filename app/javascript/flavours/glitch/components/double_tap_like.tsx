// Furstodon: double tap on a post's image, GIF or video to like it, behind
// FURSTODON_DOUBLE_TAP_LIKE_ENABLED. It only ever likes: a double tap on a
// liked post shows the icon again but never removes the like.

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';

import { statusInteraction } from '@/flavours/glitch/actions/interactions_typed';
import {
  favouriteModal,
  furstodonDoubleTapLikeEnabled,
  me,
} from '@/flavours/glitch/initial_state';
import { useAppDispatch, useAppSelector } from '@/flavours/glitch/store';

import classes from './double_tap_like.module.scss';
import { StatusLikeActiveIcon } from './status/icons';

/** Same as the double click threshold of the video player and the lightbox. */
export const DOUBLE_TAP_THRESHOLD = 250;

export interface DoubleTapLike {
  /** Likes the post, unless it is already liked. */
  onDoubleTap: () => void;
  /** Goes up with every double tap that should show the icon. */
  burst: number;
}

/**
 * Undefined when a double tap should do what it does upstream: with the switch
 * off, signed out, or without a post.
 */
export function useDoubleTapLike(statusId?: string): DoubleTapLike | undefined {
  const dispatch = useAppDispatch();
  const [burst, setBurst] = useState(0);
  const isLiked = useAppSelector(
    (state) =>
      !!statusId && !!state.statuses.getIn([statusId, 'favourited'], false),
  );

  const onDoubleTap = useCallback(() => {
    if (!isLiked) {
      dispatch(statusInteraction({ statusId, intent: 'favourite' }));
    }
    // With the confirmation dialog on, the post is not liked yet.
    if (isLiked || !favouriteModal) {
      setBurst((count) => count + 1);
    }
  }, [dispatch, isLiked, statusId]);

  return useMemo(
    () =>
      furstodonDoubleTapLikeEnabled && me && statusId
        ? { onDoubleTap, burst }
        : undefined,
    [burst, onDoubleTap, statusId],
  );
}

/**
 * Tells single taps from double taps. Further quick taps after a double tap
 * count as double taps too, so they don't fall through to the single action.
 */
export function createTapHandler() {
  let timeout: ReturnType<typeof setTimeout> | null = null;
  let lastTarget: unknown;
  let lastDoubleTap = -Infinity;

  return {
    tap(target: unknown, onSingleTap: () => void, onDoubleTap: () => void) {
      const isSecondTap = timeout !== null && lastTarget === target;
      const now = performance.now();

      if (timeout !== null) {
        clearTimeout(timeout);
        timeout = null;
      }

      if (isSecondTap || now - lastDoubleTap < DOUBLE_TAP_THRESHOLD) {
        lastDoubleTap = now;
        onDoubleTap();
        return;
      }

      lastTarget = target;
      timeout = setTimeout(() => {
        timeout = null;
        onSingleTap();
      }, DOUBLE_TAP_THRESHOLD);
    },
    cancel() {
      if (timeout !== null) {
        clearTimeout(timeout);
        timeout = null;
      }
    },
  };
}

/**
 * Wraps a tap callback so that a double tap likes instead. Returns the
 * callback itself, without any delay, when double tap like is not available.
 */
export function useTapOrLike<Args extends unknown[]>(
  like: DoubleTapLike | undefined,
  onTap: (...args: Args) => void,
) {
  const handlerRef = useRef<ReturnType<typeof createTapHandler>>(null);
  const onDoubleTap = like?.onDoubleTap;

  useEffect(
    () => () => {
      handlerRef.current?.cancel();
    },
    [],
  );

  return useMemo(() => {
    if (!onDoubleTap) {
      return onTap;
    }
    return (...args: Args) => {
      handlerRef.current ??= createTapHandler();
      // Two taps on different images of a gallery are not a double tap.
      const target = typeof args[1] === 'number' ? args[1] : undefined;
      handlerRef.current.tap(
        target,
        () => {
          onTap(...args);
        },
        onDoubleTap,
      );
    };
  }, [onDoubleTap, onTap]);
}

/** The icon over the media. The parent must be positioned. */
export const DoubleTapLikeBurst: React.FC<{ like?: DoubleTapLike }> = ({
  like,
}) => {
  if (!like?.burst) {
    return null;
  }
  return (
    <div key={like.burst} className={classes.burst} aria-hidden='true'>
      <StatusLikeActiveIcon />
    </div>
  );
};
