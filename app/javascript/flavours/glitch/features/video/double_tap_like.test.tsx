// Furstodon: double tap on the video player.

import { act } from '@testing-library/react';

import { fireEvent, render, screen } from '@/testing/rendering';

import { requestFullscreen } from '../ui/util/fullscreen';

import { Video } from './index';

vi.mock('flavours/glitch/features/ui/util/fullscreen', () => ({
  isFullscreen: () => false,
  requestFullscreen: vi.fn(),
  exitFullscreen: vi.fn(),
  attachFullscreenListener: vi.fn(),
  detachFullscreenListener: vi.fn(),
}));

const doubleTap = () => {
  const video = screen.getByLabelText('A fox', { selector: 'video' });
  act(() => {
    fireEvent.click(video);
    fireEvent.click(video);
  });
};

describe('<Video /> double tap', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('likes instead of going full screen', () => {
    const onDoubleTap = vi.fn();
    render(
      <Video
        src='https://example.com/a.mp4'
        alt='A fox'
        visible
        doubleTapLike={{ onDoubleTap, burst: 0 }}
      />,
    );
    doubleTap();

    expect(onDoubleTap).toHaveBeenCalledOnce();
    expect(requestFullscreen).not.toHaveBeenCalled();
  });

  it('goes full screen without double tap like, as upstream', () => {
    render(<Video src='https://example.com/a.mp4' alt='A fox' visible />);
    doubleTap();

    expect(requestFullscreen).toHaveBeenCalledOnce();
  });
});
