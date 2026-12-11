// Furstodon: paw favourite with FURSTODON_PAW_FAVOURITE_ENABLED off (the
// default): everything must stay as upstream.

import { IntlProvider } from 'react-intl';

import { HeartIcon } from '@phosphor-icons/react';
import { render, screen } from '@testing-library/react';

import type * as InitialState from '@/flavours/glitch/initial_state';

import { NotificationFavourite } from '../../features/notifications_v2/components/notification_favourite';
import type { NotificationGroupFavourite } from '../../models/notification_group';

import { StatusLikeIcon } from './icons';
import { StatusLikeBurstIcon } from './like_burst_icon';
import { favouriteButtonClassName } from './paw_favourite';

vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<typeof InitialState>()),
  furstodonPawFavouriteEnabled: false,
}));
vi.mock('flavours/glitch/store', () => ({ useAppSelector: () => undefined }));
vi.mock(
  '@/flavours/glitch/features/notifications_v2/components/notification_group_with_status',
  () => ({
    NotificationGroupWithStatus: ({
      labelRenderer,
    }: {
      labelRenderer: (name: React.ReactNode, total: number) => React.ReactNode;
    }) => <p>{labelRenderer('Ann', 1)}</p>,
  }),
);

describe('paw favourite (switch off)', () => {
  it('keeps the upstream heart', () => {
    expect(StatusLikeIcon).toBe(HeartIcon);
  });

  it('keeps the upstream heart burst in the action bar', () => {
    const { container } = render(<StatusLikeBurstIcon />);

    expect(container.querySelector('svg')?.getAttribute('class')).not.toMatch(
      /pawPop/,
    );
    expect(container.querySelectorAll('circle').length).toBeGreaterThan(0);
  });

  it('keeps the upstream star-icon class on legacy buttons', () => {
    expect(favouriteButtonClassName).toBe('star-icon');
  });

  it('keeps the upstream notification wording', () => {
    render(
      <IntlProvider locale='en'>
        <NotificationFavourite
          notification={
            {
              type: 'favourite',
              statusId: '1',
              sampleAccountIds: ['2'],
              latest_page_notification_at: '2026-12-10T10:00:00Z',
              notifications_count: 1,
            } as unknown as NotificationGroupFavourite
          }
          unread={false}
        />
      </IntlProvider>,
    );

    expect(screen.getByText('Ann liked your post')).toBeTruthy();
  });
});
