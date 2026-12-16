// Furstodon: story colours. Only #rrggbb values ever reach a style, the same
// rule as Story::HEX_COLOR on the server.

import type { ApiStoryJSON } from 'flavours/glitch/api_types/stories';

const HEX_COLOR = /^#[0-9a-f]{6}$/i;

export const DEFAULT_TEXT_COLOR = '#ffffff';
export const DEFAULT_BACKGROUND_COLOR = '#333333';

export const isHexColor = (value: unknown): value is string =>
  typeof value === 'string' && HEX_COLOR.test(value);

export const safeColor = (value: unknown, fallback: string) =>
  isHexColor(value) ? value : fallback;

const clamp = (value: unknown, max: number, fallback: number) =>
  typeof value === 'number' && Number.isFinite(value)
    ? Math.min(Math.max(Math.round(value), 0), max)
    : fallback;

export type StoryBackground = Pick<
  ApiStoryJSON,
  'background_color_from' | 'background_color_to' | 'background_angle'
>;

/** CSS background of a text story, built from checked values only */
export const storyBackground = (story: StoryBackground) => {
  const from = safeColor(story.background_color_from, DEFAULT_BACKGROUND_COLOR);

  if (!isHexColor(story.background_color_to)) return from;

  const angle = clamp(story.background_angle, 359, 180);
  return `linear-gradient(${angle}deg, ${from}, ${story.background_color_to})`;
};

/**
 * Where the text band goes. Moving it up by the same share of its own height
 * keeps it inside the frame at both ends.
 */
export const overlayStyle = (position: unknown, color: unknown) => {
  const top = clamp(position, 100, 50);

  return {
    top: `${top}%`,
    transform: `translateY(-${top}%)`,
    color: safeColor(color, DEFAULT_TEXT_COLOR),
  };
};

export const TEXT_COLORS = [
  '#ffffff',
  '#000000',
  '#ffd54f',
  '#ff8a65',
  '#f06292',
  '#ba68c8',
  '#4fc3f7',
  '#aed581',
];

export const BACKGROUNDS: { from: string; to: string }[] = [
  { from: '#7b1fa2', to: '#f06292' },
  { from: '#1565c0', to: '#26c6da' },
  { from: '#e65100', to: '#ffb300' },
  { from: '#1b5e20', to: '#9ccc65' },
  { from: '#b71c1c', to: '#ff8a65' },
  { from: '#263238', to: '#607d8b' },
  { from: '#311b92', to: '#4fc3f7' },
  { from: '#4e342e', to: '#d7a86e' },
];
