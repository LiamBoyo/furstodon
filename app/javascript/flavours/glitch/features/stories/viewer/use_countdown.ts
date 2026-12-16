import { useEffect, useRef } from 'react';

/** Calls back once after the given time, not counting the time spent paused */
export const useCountdown = (
  duration: number,
  running: boolean,
  onEnd: () => void,
) => {
  const remainingRef = useRef(duration);
  const onEndRef = useRef(onEnd);

  useEffect(() => {
    onEndRef.current = onEnd;
  }, [onEnd]);

  useEffect(() => {
    if (!running || remainingRef.current <= 0) return undefined;

    const startedAt = Date.now();
    const timeout = setTimeout(() => {
      remainingRef.current = 0;
      onEndRef.current();
    }, remainingRef.current);

    return () => {
      clearTimeout(timeout);
      if (remainingRef.current > 0) {
        remainingRef.current = Math.max(
          remainingRef.current - (Date.now() - startedAt),
          1,
        );
      }
    };
  }, [running]);
};
