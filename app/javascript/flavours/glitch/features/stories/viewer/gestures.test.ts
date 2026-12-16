import { classifyGesture } from './gestures';

const gesture = (dx: number, dy: number, duration = 100, startRatio = 0.5) =>
  classifyGesture({ dx, dy, duration, startRatio });

describe('story gestures', () => {
  it('taps back on the left third and on elsewhere', () => {
    expect(gesture(0, 0, 100, 0.2)).toBe('previous');
    expect(gesture(0, 0, 100, 0.4)).toBe('next');
    expect(gesture(3, -3, 100, 0.9)).toBe('next');
  });

  it('does nothing after holding', () => {
    expect(gesture(0, 0, 500)).toBeNull();
  });

  it('changes author with a swipe or a flick', () => {
    expect(gesture(-60, 10, 600)).toBe('nextAuthor');
    expect(gesture(60, 10, 600)).toBe('previousAuthor');
    expect(gesture(-30, 0, 40)).toBe('nextAuthor');
    expect(gesture(-30, 0, 600)).toBeNull();
  });

  it('closes downwards and opens the viewers upwards', () => {
    expect(gesture(5, 90, 300)).toBe('close');
    expect(gesture(5, 60, 300)).toBeNull();
    expect(gesture(5, -60, 300)).toBe('up');
  });
});
