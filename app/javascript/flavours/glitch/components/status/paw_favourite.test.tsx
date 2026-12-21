// Furstodon: paw favourite with FURSTODON_PAW_FAVOURITE_ENABLED on.
// The switch is read once at module load, so the off state has its own file
// (paw_favourite_off.test.tsx).

import { FormattedMessage, IntlProvider } from 'react-intl';

import { PawPrintIcon } from '@phosphor-icons/react';
import { render, screen } from '@testing-library/react';

import type * as InitialState from '@/flavours/glitch/initial_state';
import enMessages from '@/flavours/glitch/locales/en.json';
import huMessages from '@/flavours/glitch/locales/hu.json';

import { NotificationFavourite } from '../../features/notifications_v2/components/notification_favourite';
import type { NotificationGroupFavourite } from '../../models/notification_group';

import { StatusLikeActiveIcon, StatusLikeIcon } from './icons';
import {
  StatusLikeBurstActiveIcon,
  StatusLikeBurstIcon,
} from './like_burst_icon';
import {
  favouriteButtonClassName,
  PawFavouriteActiveIcon,
  PawFavouriteIcon,
  PawFavouritePopActiveIcon,
  PawFavouritePopIcon,
  pawLikeMessages,
} from './paw_favourite';

vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<typeof InitialState>()),
  furstodonPawFavouriteEnabled: true,
}));
vi.mock('flavours/glitch/store', () => ({ useAppSelector: () => undefined }));
// Renders only what NotificationFavourite chooses: its icon and its label.
vi.mock(
  '@/flavours/glitch/features/notifications_v2/components/notification_group_with_status',
  () => ({
    NotificationGroupWithStatus: ({
      icon: Icon,
      labelRenderer,
      count,
    }: {
      icon: React.FC<{ 'data-testid'?: string }>;
      labelRenderer: (name: React.ReactNode, total: number) => React.ReactNode;
      count: number;
    }) => (
      <div>
        <Icon data-testid='notification-icon' />
        <p>{labelRenderer('Ann', count)}</p>
      </div>
    ),
  }),
);

const notification = (count: number) =>
  ({
    type: 'favourite',
    statusId: '1',
    sampleAccountIds: ['2'],
    latest_page_notification_at: '2026-12-10T10:00:00Z',
    notifications_count: count,
  }) as unknown as NotificationGroupFavourite;

const renderWithMessages = (
  ui: React.ReactElement,
  locale: 'en' | 'hu',
  messages: Record<string, string>,
) =>
  render(
    <IntlProvider locale={locale} messages={messages}>
      {ui}
    </IntlProvider>,
  );

const pathOf = (container: Element | null) =>
  container?.querySelector('path')?.getAttribute('d');

describe('paw favourite (switch on)', () => {
  it('uses the paw for the like icons everywhere StatusLikeIcon is used', () => {
    expect(StatusLikeIcon).toBe(PawFavouriteIcon);
    expect(StatusLikeActiveIcon).toBe(PawFavouriteActiveIcon);
  });

  it('uses the pop icons, without the heart burst, in the action bar', () => {
    expect(StatusLikeBurstIcon).toBe(PawFavouritePopIcon);
    expect(StatusLikeBurstActiveIcon).toBe(PawFavouritePopActiveIcon);

    const { container } = render(<StatusLikeBurstIcon />);
    const svg = container.querySelector('svg');

    expect(svg?.getAttribute('class')).toMatch(/pawPop/);
    expect(container.querySelectorAll('circle')).toHaveLength(0);
  });

  it('renders an outlined paw when not liked and a filled paw when liked', () => {
    const outline = render(<StatusLikeBurstIcon />).container;
    const filled = render(<StatusLikeBurstActiveIcon />).container;
    const regularPaw = render(<PawPrintIcon weight='regular' />).container;
    const fillPaw = render(<PawPrintIcon weight='fill' />).container;

    for (const icon of [outline, filled]) {
      expect(icon.querySelectorAll('svg')).toHaveLength(1);
      expect(icon.querySelector('svg')?.getAttribute('class')).toMatch(
        /pawPop/,
      );
      expect(icon.querySelector('svg')?.getAttribute('fill')).toBe(
        'currentColor',
      );
    }

    expect(pathOf(outline)).toBeTruthy();
    expect(pathOf(outline)).toEqual(pathOf(regularPaw));
    expect(pathOf(filled)).toEqual(pathOf(fillPaw));
    expect(pathOf(outline)).not.toEqual(pathOf(filled));
  });

  it('marks legacy favourite buttons for the pop instead of the spin', () => {
    expect(favouriteButtonClassName).toBe('star-icon paw-icon');
  });

  it.each([
    ['en', enMessages, 'Paw', 'Remove paw'],
    ['hu', huMessages, 'Mancs', 'Mancs visszavonása'],
  ] as const)('labels the button in %s', (locale, messages, like, remove) => {
    renderWithMessages(
      <>
        <FormattedMessage {...pawLikeMessages.like} />|
        <FormattedMessage {...pawLikeMessages.removeLike} />
      </>,
      locale,
      messages,
    );

    expect(screen.getByText(`${like}|${remove}`)).toBeTruthy();
  });

  it('says "mancsot nyomott" in the Hungarian notification', () => {
    renderWithMessages(
      <NotificationFavourite notification={notification(1)} unread={false} />,
      'hu',
      huMessages,
    );

    expect(
      screen.getByText('Ann mancsot nyomott a bejegyzésedre'),
    ).toBeTruthy();
  });

  it('counts the others in the Hungarian notification', () => {
    renderWithMessages(
      <NotificationFavourite notification={notification(3)} unread={false} />,
      'hu',
      huMessages,
    );

    expect(screen.getByRole('paragraph').textContent).toBe(
      'Ann és 2 másik mancsot nyomott a bejegyzésedre',
    );
  });

  it('shows a filled paw on the notification', () => {
    renderWithMessages(
      <NotificationFavourite notification={notification(1)} unread={false} />,
      'en',
      enMessages,
    );

    expect(screen.getByText('Ann pawed your post')).toBeTruthy();

    const icon = screen.getByTestId('notification-icon');
    const paw = render(<PawFavouriteActiveIcon />).container;

    expect(pathOf(icon)).toBeTruthy();
    expect(pathOf(icon)).toEqual(pathOf(paw));
  });
});
