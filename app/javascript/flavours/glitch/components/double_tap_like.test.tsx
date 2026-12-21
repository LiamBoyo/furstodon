// Furstodon: double tap to like with FURSTODON_DOUBLE_TAP_LIKE_ENABLED on.

import { useCallback } from 'react';

import { act, fireEvent, render, screen } from '@testing-library/react';

import type * as InitialState from '@/flavours/glitch/initial_state';

import {
  DOUBLE_TAP_THRESHOLD,
  DoubleTapLikeBurst,
  useDoubleTapLike,
  useTapOrLike,
} from './double_tap_like';

const mocks = vi.hoisted(() => ({
  enabled: true,
  me: '1',
  favouriteModal: false,
  favourited: false,
  dispatch: vi.fn(),
}));

vi.mock('@/flavours/glitch/initial_state', async (importOriginal) => {
  const original = await importOriginal<typeof InitialState>();
  return {
    ...original,
    get furstodonDoubleTapLikeEnabled() {
      return mocks.enabled;
    },
    get me() {
      return mocks.me;
    },
    get favouriteModal() {
      return mocks.favouriteModal;
    },
  };
});
vi.mock('@/flavours/glitch/store', () => ({
  useAppDispatch: () => mocks.dispatch,
  useAppSelector: (selector: (state: unknown) => unknown) =>
    selector({ statuses: { getIn: () => mocks.favourited } }),
}));
vi.mock('@/flavours/glitch/actions/interactions_typed', () => ({
  statusInteraction: (payload: unknown) => payload,
}));

const onOpen = vi.fn();

const Gallery: React.FC<{ statusId?: string }> = ({ statusId }) => {
  const like = useDoubleTapLike(statusId);
  const onTap = useTapOrLike(like, onOpen as (...args: unknown[]) => void);
  const handleClick = useCallback(
    (event: React.MouseEvent<HTMLButtonElement>) => {
      onTap('media', Number(event.currentTarget.value));
    },
    [onTap],
  );
  return (
    <div data-testid='root'>
      {[0, 1].map((index) => (
        <button key={index} type='button' value={index} onClick={handleClick}>
          {`image ${index}`}
        </button>
      ))}
      <DoubleTapLikeBurst like={like} />
    </div>
  );
};

const tap = (index = 0) => {
  fireEvent.click(screen.getByText(`image ${index}`));
};
const wait = (ms = DOUBLE_TAP_THRESHOLD) => {
  act(() => {
    vi.advanceTimersByTime(ms);
  });
};
const burst = () => screen.getByTestId('root').querySelector('svg');

describe('double tap to like', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.clearAllMocks();
    Object.assign(mocks, {
      enabled: true,
      me: '1',
      favouriteModal: false,
      favourited: false,
    });
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('likes on a double tap and does not open the media', () => {
    render(<Gallery statusId='5' />);
    tap();
    tap();
    wait();

    expect(mocks.dispatch).toHaveBeenCalledExactlyOnceWith({
      statusId: '5',
      intent: 'favourite',
    });
    expect(burst()).not.toBeNull();
    expect(onOpen).not.toHaveBeenCalled();
  });

  it('opens the media on a single tap, after the threshold', () => {
    render(<Gallery statusId='5' />);
    tap(1);
    expect(onOpen).not.toHaveBeenCalled();
    wait();

    expect(onOpen).toHaveBeenCalledExactlyOnceWith('media', 1);
    expect(mocks.dispatch).not.toHaveBeenCalled();
  });

  it('never removes a like, but still shows the icon', () => {
    mocks.favourited = true;
    render(<Gallery statusId='5' />);
    tap();
    tap();

    expect(mocks.dispatch).not.toHaveBeenCalled();
    expect(burst()).not.toBeNull();
  });

  it('does not open the media on a quick third tap', () => {
    render(<Gallery statusId='5' />);
    tap();
    tap();
    tap();
    wait();

    expect(onOpen).not.toHaveBeenCalled();
  });

  it('does not take taps on two images for a double tap', () => {
    render(<Gallery statusId='5' />);
    tap(0);
    tap(1);
    wait();

    expect(mocks.dispatch).not.toHaveBeenCalled();
    expect(onOpen).toHaveBeenCalledExactlyOnceWith('media', 1);
  });

  it('leaves the icon out while the confirmation dialog is open', () => {
    mocks.favouriteModal = true;
    render(<Gallery statusId='5' />);
    tap();
    tap();

    expect(mocks.dispatch).toHaveBeenCalledOnce();
    expect(burst()).toBeNull();
  });

  it('does not open the media after it is gone', () => {
    const { unmount } = render(<Gallery statusId='5' />);
    tap();
    unmount();
    wait();

    expect(onOpen).not.toHaveBeenCalled();
  });

  it.each([
    ['with the switch off', { enabled: false }, '5'],
    ['when signed out', { me: undefined }, '5'],
    ['without a post', {}, undefined],
  ])('opens the media at once %s', (_name, state, statusId) => {
    Object.assign(mocks, state);
    render(<Gallery statusId={statusId} />);
    tap();

    expect(onOpen).toHaveBeenCalledOnce();
    tap();
    expect(mocks.dispatch).not.toHaveBeenCalled();
  });
});
