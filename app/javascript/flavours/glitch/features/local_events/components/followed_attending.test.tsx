import { IntlProvider } from 'react-intl';

import { fireEvent } from '@testing-library/react';

import type {
  ApiLocalEventFollowedAttendingJSON,
  LocalEventParticipationStatus,
} from '@/flavours/glitch/api_types/local_events';
import hu from '@/flavours/glitch/locales/hu.json';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import {
  FollowedAttending,
  FollowedAttendingCount,
} from './followed_attending';

const sample = (name: string, status: LocalEventParticipationStatus) => ({
  status,
  account: accountFactoryAPI({
    id: name,
    acct: name.toLowerCase(),
    username: name.toLowerCase(),
    display_name: name,
  }),
});

const summary = (
  going: number,
  interested: number,
  accounts: ReturnType<typeof sample>[],
): ApiLocalEventFollowedAttendingJSON => ({
  going_count: going,
  interested_count: interested,
  accounts,
});

const fox = (status: LocalEventParticipationStatus) =>
  sample('FastFox', status);
const wolf = (status: LocalEventParticipationStatus) =>
  sample('ThunderWolf', status);

const text = (node: React.ReactElement, locale = 'en') => {
  const { container } = render(
    locale === 'en' ? (
      node
    ) : (
      <IntlProvider locale={locale} messages={hu}>
        {node}
      </IntlProvider>
    ),
  );

  return container.textContent;
};

describe('FollowedAttending', () => {
  it.each([
    [summary(1, 0, [fox('going')]), 'FastFox is going', 'FastFox részt vesz'],
    [
      summary(0, 1, [fox('interested')]),
      'FastFox is interested',
      'FastFox érdeklődik',
    ],
    [
      summary(2, 0, [fox('going'), wolf('going')]),
      'FastFox and ThunderWolf are going',
      'FastFox és ThunderWolf részt vesznek',
    ],
    [
      summary(0, 2, [fox('interested'), wolf('interested')]),
      'FastFox and ThunderWolf are interested',
      'FastFox és ThunderWolf érdeklődnek',
    ],
    [
      summary(1, 1, [fox('going'), wolf('interested')]),
      'FastFox is going, ThunderWolf is interested',
      'FastFox részt vesz, ThunderWolf érdeklődik',
    ],
    [
      summary(3, 0, [fox('going'), wolf('going')]),
      'FastFox, ThunderWolf and 1 other account you follow are going',
      'FastFox, ThunderWolf és még 1 követett fiók részt vesznek',
    ],
    [
      summary(0, 5, [fox('interested'), wolf('interested')]),
      'FastFox, ThunderWolf and 3 other accounts you follow are interested',
      'FastFox, ThunderWolf és még 3 követett fiók érdeklődnek',
    ],
    [
      summary(20, 8, [fox('going'), wolf('going')]),
      'FastFox, ThunderWolf and 26 other accounts you follow are going or interested',
      'FastFox, ThunderWolf és még 26 követett fiók részt vesznek vagy érdeklődnek',
    ],
  ])('says %#: "%s" / "%s"', (value, english, hungarian) => {
    expect(text(<FollowedAttending summary={value} />)).toBe(english);
    expect(text(<FollowedAttending summary={value} />, 'hu')).toBe(hungarian);
  });

  it('links the names to the profiles', () => {
    render(<FollowedAttending summary={summary(1, 0, [fox('going')])} />);

    expect(
      screen.getByRole('link', { name: 'FastFox' }).getAttribute('href'),
    ).toBe('/@fastfox');
  });

  it('makes the others a button when the full list can be opened', () => {
    const onShowAll = vi.fn();

    render(
      <FollowedAttending
        summary={summary(28, 0, [fox('going'), wolf('going')])}
        onShowAll={onShowAll}
      />,
    );
    fireEvent.click(
      screen.getByRole('button', { name: '26 other accounts you follow' }),
    );

    expect(onShowAll).toHaveBeenCalledTimes(1);
  });

  it('shows nothing without followed participants', () => {
    expect(text(<FollowedAttending summary={null} />)).toBe('');
    expect(text(<FollowedAttending summary={summary(0, 0, [])} />)).toBe('');
  });
});

describe('FollowedAttendingCount', () => {
  it('gives only the number', () => {
    const value = summary(2, 1, [fox('going'), wolf('going')]);

    expect(text(<FollowedAttendingCount summary={value} />)).toBe(
      '3 accounts you follow',
    );
    expect(text(<FollowedAttendingCount summary={value} />, 'hu')).toBe(
      '3 követett fiók',
    );
  });
});
