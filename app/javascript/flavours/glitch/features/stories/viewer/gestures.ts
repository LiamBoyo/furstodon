// Furstodon: touch and mouse gestures of the stories viewer

import { useCallback, useEffect, useRef } from 'react';

/** Pressing longer than this pauses instead of tapping */
export const HOLD_DELAY = 200;

const TAP_DISTANCE = 10;
const SWIPE_DISTANCE = 50;
const CLOSE_DISTANCE = 80;
const FLICK_DISTANCE = 20;
// Pixels per millisecond
const FLICK_SPEED = 0.5;

export type Gesture =
  | 'next'
  | 'previous'
  | 'nextAuthor'
  | 'previousAuthor'
  | 'close'
  | 'up';

/** The left third goes back, the rest goes on, whatever the text direction */
export const classifyGesture = ({
  dx,
  dy,
  duration,
  startRatio,
}: {
  dx: number;
  dy: number;
  duration: number;
  startRatio: number;
}): Gesture | null => {
  const x = Math.abs(dx);
  const y = Math.abs(dy);

  if (Math.max(x, y) < TAP_DISTANCE) {
    if (duration >= HOLD_DELAY) return null;
    return startRatio < 1 / 3 ? 'previous' : 'next';
  }

  if (x > y) {
    const flicked =
      x > FLICK_DISTANCE && x / Math.max(duration, 1) > FLICK_SPEED;
    if (x <= SWIPE_DISTANCE && !flicked) return null;
    return dx < 0 ? 'nextAuthor' : 'previousAuthor';
  }

  if (dy > CLOSE_DISTANCE) return 'close';
  return dy < -SWIPE_DISTANCE ? 'up' : null;
};

interface Press {
  pointerId: number;
  x: number;
  y: number;
  startedAt: number;
  startRatio: number;
}

export const useStoryGestures = ({
  onGesture,
  onHold,
}: {
  onGesture: (gesture: Gesture) => void;
  onHold: (holding: boolean) => void;
}) => {
  const pressRef = useRef<Press | null>(null);
  const holdRef = useRef<ReturnType<typeof setTimeout>>(undefined);

  const release = useCallback(() => {
    clearTimeout(holdRef.current);
    pressRef.current = null;
    onHold(false);
  }, [onHold]);

  useEffect(
    () => () => {
      clearTimeout(holdRef.current);
    },
    [],
  );

  const onPointerDown = useCallback(
    (e: React.PointerEvent<HTMLElement>) => {
      if (e.button !== 0) return;
      // A second finger cancels the gesture
      if (pressRef.current) {
        release();
        return;
      }

      const { left, width } = e.currentTarget.getBoundingClientRect();
      pressRef.current = {
        pointerId: e.pointerId,
        x: e.clientX,
        y: e.clientY,
        startedAt: Date.now(),
        startRatio: width > 0 ? (e.clientX - left) / width : 1,
      };
      holdRef.current = setTimeout(() => {
        onHold(true);
      }, HOLD_DELAY);
    },
    [onHold, release],
  );

  const onPointerUp = useCallback(
    (e: React.PointerEvent<HTMLElement>) => {
      const press = pressRef.current;
      if (press?.pointerId !== e.pointerId) return;

      release();
      const gesture = classifyGesture({
        dx: e.clientX - press.x,
        dy: e.clientY - press.y,
        duration: Date.now() - press.startedAt,
        startRatio: press.startRatio,
      });
      if (gesture) onGesture(gesture);
    },
    [onGesture, release],
  );

  return { onPointerDown, onPointerUp, onPointerCancel: release };
};
