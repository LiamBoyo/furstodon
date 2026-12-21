import { IntlProvider } from 'react-intl';

import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import hu from '@/flavours/glitch/locales/hu.json';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import {
  BANNER_VARIANTS,
  EventFeedCard,
  bannerVariant,
} from './event_feed_card';

const makeEvent = (
  overrides: Partial<ApiLocalEventJSON> = {},
): ApiLocalEventJSON => ({
  id: '1',
  slug: 'mff',
  title: 'Midwest FurFest',
  short_tag: null,
  description: '',
  // Noon UTC: the 24th in every test time zone
  starts_at: '2026-12-24T12:00:00.000Z',
  ends_at: null,
  location: 'Rosemont, IL',
  url: null,
  visibility: 'public',
  hidden: false,
  ended: false,
  interested_count: 0,
  going_count: 0,
  participants_count: 0,
  participation: null,
  created_at: '2026-12-01T10:00:00.000Z',
  updated_at: '2026-12-01T10:00:00.000Z',
  account: accountFactoryAPI(),
  followed_attending: null,
  ...overrides,
});

const follower = (id: string, name: string) => ({
  status: 'going' as const,
  account: accountFactoryAPI({
    id,
    display_name: name,
    avatar_static: `https://example.com/${id}.png`,
  }),
});

const renderCard = (event: ApiLocalEventJSON, coverUrl: string | null = null) =>
  render(
    <ul>
      <EventFeedCard event={event} coverUrl={coverUrl} />
    </ul>,
  );

describe('bannerVariant', () => {
  it('always gives the same gradient for a slug, within the palette', () => {
    const slugs = ['mff', 'eurofurence', 'furmeet-budapest', 'a', 'z-2'];

    slugs.forEach((slug) => {
      const variant = bannerVariant(slug);
      expect(variant).toBe(bannerVariant(slug));
      expect(variant).toBeGreaterThanOrEqual(0);
      expect(variant).toBeLessThan(BANNER_VARIANTS);
    });
  });

  it('spreads events over different gradients', () => {
    const variants = new Set(
      Array.from({ length: 30 }, (_, i) => bannerVariant(`furmeet-${i}`)),
    );

    expect(variants.size).toBeGreaterThan(3);
  });
});

describe('EventFeedCard', () => {
  it('is one link to the event with the name, a meta line and the date badge', () => {
    const { container } = renderCard(makeEvent());

    const links = screen.getAllByRole('link');
    expect(links).toHaveLength(1);
    expect(links[0]?.getAttribute('href')).toBe('/events/mff');
    expect(screen.getByText('Midwest FurFest')).toBeTruthy();
    expect(screen.getByText('Rosemont, IL')).toBeTruthy();

    const badge = container.querySelector('.events-feed-card__date');
    expect(badge?.getAttribute('dateTime')).toBe('2026-12-24T12:00:00.000Z');
    expect(
      container.querySelector('.events-feed-card__date__month')?.textContent,
    ).toBe('Dec');
    expect(
      container.querySelector('.events-feed-card__date__day')?.textContent,
    ).toBe('24');
    // Month and day only: the time is in the meta line
    expect(badge?.querySelectorAll('[aria-hidden]')).toHaveLength(2);
    expect(container.querySelector('.events-feed-card__date__time')).toBeNull();
  });

  it('puts the time and the place in one meta line under the title', () => {
    const { container } = renderCard(makeEvent());

    const meta = container.querySelector('.events-feed-card__meta');
    expect(
      container.querySelector('.events-feed-card__title')?.nextElementSibling,
    ).toBe(meta);
    expect(meta?.textContent).toMatch(/^\d{1,2}:\d{2}\s?[AP]M · Rosemont, IL$/);
  });

  it('keeps the full date with the time for screen readers', () => {
    const { container } = renderCard(makeEvent());

    const time = container.querySelector('.events-feed-card__meta__time');
    const srOnly = container.querySelector('.events-feed-card__date .sr-only');

    expect(srOnly?.textContent).toContain('Dec');
    expect(srOnly?.textContent).toContain(time?.textContent);
    // The time and the dot are only for the eye, the place is read out
    expect(time?.getAttribute('aria-hidden')).toBe('true');
    expect(
      container
        .querySelector('.events-feed-card__meta__separator')
        ?.getAttribute('aria-hidden'),
    ).toBe('true');
    expect(
      container
        .querySelector('.events-feed-card__meta__location')
        ?.hasAttribute('aria-hidden'),
    ).toBe(false);
  });

  it('shows only the time when there is no place', () => {
    const { container } = renderCard(makeEvent({ location: '' }));

    expect(
      container.querySelector('.events-feed-card__meta')?.textContent,
    ).toMatch(/^\d{1,2}:\d{2}\s?[AP]M$/);
    expect(
      container.querySelector('.events-feed-card__meta__separator'),
    ).toBeNull();
    expect(
      container.querySelector('.events-feed-card__meta__location'),
    ).toBeNull();
  });

  it('shows a gradient banner picked from the slug without a cover', () => {
    const { container } = renderCard(makeEvent());

    expect(
      container.querySelector(
        `.events-feed-card__banner--${bannerVariant('mff')}`,
      ),
    ).not.toBeNull();
    expect(container.querySelector('.events-feed-card__banner img')).toBeNull();
  });

  it('shows the cover in the banner when there is one', () => {
    const { container } = renderCard(
      makeEvent(),
      'https://example.com/cover.jpg',
    );

    const img = container.querySelector('.events-feed-card__banner--cover img');
    expect(img?.getAttribute('src')).toBe('https://example.com/cover.jpg');
    expect(img?.getAttribute('alt')).toBe('');
  });

  it('ignores a cover that is not http(s)', () => {
    const { container } = renderCard(makeEvent(), 'javascript:alert(1)');

    expect(container.querySelector('.events-feed-card__banner img')).toBeNull();
  });

  it('shows up to three followed avatars and the text, as plain names, highlighted', () => {
    const { container } = renderCard(
      makeEvent({
        followed_attending: {
          going_count: 4,
          interested_count: 0,
          accounts: [
            follower('1', 'FastFox'),
            follower('2', 'ThunderWolf'),
            follower('3', 'SleepyOtter'),
            follower('4', 'BusyBee'),
          ],
        },
      }),
    );

    expect(
      container.querySelectorAll('.events-feed-card__avatars img'),
    ).toHaveLength(3);
    expect(
      container.querySelector('.events-feed-card__attendance__text')
        ?.textContent,
    ).toContain('FastFox');
    // No links nested in the card link
    expect(screen.getAllByRole('link')).toHaveLength(1);
    expect(
      container.querySelector('.events-feed-card--followed'),
    ).not.toBeNull();
  });

  it('gives the number going without followed participants', () => {
    const { container } = renderCard(makeEvent({ going_count: 5 }));

    expect(
      container.querySelector('.events-feed-card__attendance')?.textContent,
    ).toBe('5 going');
    expect(container.querySelector('.events-feed-card--followed')).toBeNull();
  });

  it('says it in Hungarian too', () => {
    const { container } = render(
      <IntlProvider locale='hu' messages={hu}>
        <ul>
          <EventFeedCard event={makeEvent({ going_count: 5 })} />
        </ul>
      </IntlProvider>,
    );

    expect(
      container.querySelector('.events-feed-card__attendance')?.textContent,
    ).toBe('5 részt vesz');
    // 24-hour time in Hungarian, as everywhere else in the UI
    expect(
      container.querySelector('.events-feed-card__meta')?.textContent,
    ).toMatch(/^\d{2}:\d{2} · Rosemont, IL$/);
    expect(
      container.querySelector('.events-feed-card__date__month')?.textContent,
    ).toBe('dec.');
  });

  it('has no bottom row when nobody is going', () => {
    const { container } = renderCard(
      makeEvent({ going_count: 0, interested_count: 3 }),
    );

    expect(container.querySelector('.events-feed-card__attendance')).toBeNull();
  });
});
