// Furstodon: the events block has one fixed height (see furstodon.scss), so
// an event card must fit in it at its fullest: a two-line title, the meta
// line and the bottom row. jsdom does no layout, so this adds up the sizes
// from the compiled styles, for the worst case.

import path from 'node:path';

import { compile } from 'sass';

const STYLES = path.resolve(
  __dirname,
  '../../../styles/mastodon/furstodon.scss',
);

const css = compile(STYLES).css;

/** The declarations of a rule whose selector is exactly `selector` */
const rule = (selector: string) => {
  const escaped = selector.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const match = new RegExp(`(?:^|\\n)${escaped} \\{([^}]*)\\}`).exec(css);
  if (!match?.[1]) throw new Error(`No rule for ${selector}`);

  return Object.fromEntries(
    match[1]
      .split(';')
      .map((declaration) => declaration.trim())
      .filter(Boolean)
      .map((declaration) => {
        const colon = declaration.indexOf(':');
        return [
          declaration.slice(0, colon).trim(),
          declaration.slice(colon + 1).trim(),
        ];
      }),
  ) as Record<string, string | undefined>;
};

const px = (value: string | undefined) => {
  const match = /^(-?\d+(?:\.\d+)?)px$/.exec(value ?? '');
  if (!match?.[1]) throw new Error(`Not a px value: ${value}`);
  return Number(match[1]);
};

/** "10px 0 12px" => [top, bottom] */
const verticalPadding = (value: string | undefined): [number, number] => {
  const parts = (value ?? '')
    .split(/\s+/)
    .map((part) => (part === '0' ? 0 : px(part)));
  const top = parts[0] ?? 0;
  return [top, parts[2] ?? top];
};

// The header row is as tall as the dismiss button (a 20px icon, 4px padding)
const HEADER_HEIGHT = 28;
// Room for a classic horizontal scrollbar under the cards
const SCROLLBAR = 12;
const CARD_BORDER = 2;

describe('events feed card layout', () => {
  const block = rule('.events-feed-block');
  const card = rule('.events-feed-card');
  const top = rule('.events-feed-card__top');
  const text = rule('.events-feed-card__text');
  const title = rule('.events-feed-card__title');
  const meta = rule('.events-feed-card__meta');
  const badge = rule('.events-feed-card__date');
  const attendance = rule('.events-feed-card__attendance');

  it('fits a two-line title, the meta line and the bottom row in the fixed height', () => {
    const [blockTop, blockBottom] = verticalPadding(block.padding);
    const [cardTop, cardBottom] = verticalPadding(card.padding);

    const cardHeight =
      px(block.height) -
      blockTop -
      blockBottom -
      HEADER_HEIGHT -
      px(block.gap) -
      SCROLLBAR;
    const room = cardHeight - cardTop - cardBottom - CARD_BORDER;

    const textHeight =
      2 * px(title['line-height']) + px(text.gap) + px(meta['line-height']);
    const topHeight = Math.max(textHeight, px(badge.height));
    const needed = topHeight + px(attendance.height);

    expect(px(block.height)).toBe(196);
    expect(needed).toBeLessThanOrEqual(room);
    expect(px(top.gap)).toBeGreaterThan(0);
  });

  it('keeps the title to two lines, breaking long words', () => {
    expect(title.overflow).toBe('hidden');
    expect(title['-webkit-line-clamp']).toBe('2');
    expect(title['overflow-wrap']).toBe('anywhere');
  });

  it('keeps the meta line to one line with an ellipsis', () => {
    expect(meta.display).toBe('block');
    expect(meta.overflow).toBe('hidden');
    expect(meta['white-space']).toBe('nowrap');
    expect(meta['text-overflow']).toBe('ellipsis');
    expect(text['min-width']).toBe('0');
  });

  it('keeps the month and day inside the badge, centred', () => {
    expect(badge['box-sizing']).toBe('border-box');
    expect(badge.overflow).toBe('hidden');
    expect(badge['white-space']).toBe('nowrap');
    expect(badge['align-items']).toBe('center');
    expect(badge['justify-content']).toBe('center');

    const month = rule('.events-feed-card__date__month');
    const day = rule('.events-feed-card__date__day');
    // line-height 1: the two lines and the gap stay inside the border
    const content =
      px(month['font-size']) + px(badge.gap) + px(day['font-size']);
    expect(content).toBeLessThanOrEqual(px(badge.height) - CARD_BORDER);
    expect(badge['line-height']).toBe('1');
    // The time moved to the meta line
    expect(css).not.toContain('.events-feed-card__date__time');
  });
});
