import { StrictMode } from 'react';

import { IntlProvider } from 'react-intl';

import { Route, Router } from 'react-router';

import { act, fireEvent, render, screen } from '@testing-library/react';
import { AxiosError } from 'axios';
import type { AxiosResponse } from 'axios';
import { createMemoryHistory } from 'history';

import { makeGroup, makeStory, makeTray } from '../test_helpers';
import { getStoryTray, resetStoryTray } from '../tray_store';

import { StoryViewer } from '.';
import { STORY_DURATION, VIEW_DELAY } from './story';

const api = vi.hoisted(() => ({
  apiGetStoryTray: vi.fn(),
  apiGetStory: vi.fn(),
  apiGetStoryMedia: vi.fn(),
  apiViewStory: vi.fn(),
  apiDeleteStory: vi.fn(),
  apiGetStoryViewers: vi.fn(),
  apiRemoveOwnStoryTag: vi.fn(),
  apiReportStory: vi.fn(),
}));

vi.mock('flavours/glitch/api/stories', () => api);
vi.mock('flavours/glitch/hooks/useBodyScrollLock', () => ({
  useBodyScrollLock: () => undefined,
}));
vi.mock('flavours/glitch/store', async (importOriginal) => ({
  ...(await importOriginal<object>()),
  useAppDispatch: () => vi.fn(),
  useAppSelector: () => [],
}));
vi.mock('@unhead/react/helmet', () => ({ Helmet: () => null }));

const notFound = () =>
  new AxiosError('gone', undefined, undefined, undefined, {
    status: 404,
  } as AxiosResponse);

const tray = makeTray({
  own: { stories: [{ id: 'o1', created_at: '', under_review: false }] },
  following: [
    makeGroup('ann', { a1: false, a2: false }),
    makeGroup('bea', { b1: false }),
  ],
});

const flush = (time = 0) =>
  act(async () => {
    await vi.advanceTimersByTimeAsync(time);
  });

const open = async (id: string, { direct = false, strict = false } = {}) => {
  const history = createMemoryHistory({
    initialEntries: direct ? [`/stories/${id}`] : ['/home'],
  });
  if (!direct) history.push(`/stories/${id}`, { fromMastodon: true });

  const view = render(
    <Router history={history}>
      <IntlProvider locale='en'>
        <Route path='/stories/:id' component={StoryViewer} />
      </IntlProvider>
    </Router>,
    { wrapper: strict ? StrictMode : undefined },
  );
  await flush();
  return { history, ...view };
};

const press = (key: string) => {
  fireEvent.keyDown(document.activeElement ?? document.body, { key });
};

describe('StoryViewer', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    localStorage.setItem('furstodon-stories-notice', '1');
    Object.values(api).forEach((fn) => fn.mockReset());
    api.apiGetStoryTray.mockResolvedValue(tray);
    api.apiGetStory.mockImplementation((id: string) =>
      Promise.resolve(makeStory(id, { own: id.startsWith('o') })),
    );
    api.apiViewStory.mockResolvedValue({});
    api.apiDeleteStory.mockResolvedValue({});
    api.apiGetStoryViewers.mockResolvedValue({ count: 0, accounts: [] });
    resetStoryTray(tray);
  });

  afterEach(() => {
    vi.useRealTimers();
    localStorage.clear();
  });

  it('plays on by itself, records views and closes after the last one', async () => {
    const { history } = await open('a1');
    expect(screen.getByText('Caption a1')).toBeTruthy();
    expect(screen.getByRole('dialog').getAttribute('aria-label')).toBe(
      'Story by ann',
    );

    await flush(VIEW_DELAY);
    expect(api.apiViewStory).toHaveBeenCalledWith('a1');
    expect(getStoryTray()?.following[0]?.unseen_count).toBe(1);

    await flush(STORY_DURATION);
    expect(screen.getByText('Caption a2')).toBeTruthy();
    await flush(STORY_DURATION);
    expect(screen.getByText('Caption b1')).toBeTruthy();
    await flush(STORY_DURATION);
    expect(history.location.pathname).toBe('/home');
  });

  it('does not count a story that was skipped at once', async () => {
    await open('a1');
    await flush(VIEW_DELAY / 2);
    press('ArrowRight');
    await flush();

    expect(screen.getByText('Caption a2')).toBeTruthy();
    expect(api.apiViewStory).not.toHaveBeenCalled();
  });

  it('never records views of own stories', async () => {
    await open('o1');
    await flush(STORY_DURATION / 2);

    expect(screen.getByText('Caption o1')).toBeTruthy();
    expect(api.apiViewStory).not.toHaveBeenCalled();
  });

  it('silently skips a story that is gone', async () => {
    api.apiGetStory.mockImplementation((id: string) =>
      id === 'a1' ? Promise.reject(notFound()) : Promise.resolve(makeStory(id)),
    );
    await open('a1');
    await flush();

    expect(screen.getByText('Caption a2')).toBeTruthy();
    expect(screen.queryByRole('alert')).toBeNull();
    expect(getStoryTray()?.following[0]?.stories).toHaveLength(1);
  });

  it('offers another try when the network fails', async () => {
    api.apiGetStory.mockRejectedValueOnce(new Error('offline'));
    await open('a1');

    fireEvent.click(screen.getByRole('button', { name: 'Try again' }));
    await flush();
    expect(screen.getByText('Caption a1')).toBeTruthy();
  });

  it('asks for a new image address once the old one is 45 seconds old', async () => {
    api.apiGetStory.mockImplementation((id: string) =>
      Promise.resolve(
        makeStory(id, {
          kind: 'image',
          image_url: `https://example.com/${id}.jpg`,
          image_url_expires_in: 60,
        }),
      ),
    );
    await open('a1');
    press('ArrowRight');
    await flush(10_000);
    press('ArrowLeft');
    await flush();
    const requests = (id: string) =>
      api.apiGetStory.mock.calls.filter(([arg]) => arg === id).length;
    expect(requests('a1')).toBe(1);

    press('ArrowRight');
    await flush(40_000);
    press('ArrowLeft');
    await flush();
    expect(requests('a1')).toBe(2);
  });

  it('shows images that come through the server, also in strict mode', async () => {
    const revoke = vi.fn();
    URL.createObjectURL = vi.fn(() => 'blob:image');
    URL.revokeObjectURL = revoke;
    api.apiGetStoryMedia.mockResolvedValue(new Blob(['x']));
    api.apiGetStory.mockResolvedValue(
      makeStory('x1', {
        kind: 'image',
        description: 'Picture',
        image_url: null,
        media_path: '/media',
      }),
    );
    const { unmount } = await open('x1', { strict: true });

    expect(screen.getByAltText('Picture').getAttribute('src')).toBe(
      'blob:image',
    );
    expect(revoke).not.toHaveBeenCalled();

    unmount();
    expect(revoke).toHaveBeenCalledWith('blob:image');
  });

  it('waits for the image, and tries a broken one only twice', async () => {
    api.apiGetStory.mockImplementation((id: string) =>
      Promise.resolve(
        makeStory(id, {
          kind: 'image',
          description: `Picture ${id}`,
          image_url: `https://example.com/${id}.jpg`,
        }),
      ),
    );
    await open('a1');
    await flush(STORY_DURATION * 2);

    fireEvent.error(screen.getByAltText('Picture a1'));
    await flush();
    fireEvent.error(screen.getByAltText('Picture a1'));
    await flush();
    expect(screen.getByAltText('Picture a2')).toBeTruthy();
  });

  it('pauses with space and while a panel is open', async () => {
    await open('a1');
    press(' ');
    await flush(STORY_DURATION * 2);
    expect(screen.getByText('Caption a1')).toBeTruthy();

    press(' ');
    fireEvent.click(screen.getByRole('button', { name: 'Story options' }));
    await flush(STORY_DURATION * 2);
    expect(screen.getByText('Caption a1')).toBeTruthy();

    // Escape closes the panel first, then the viewer
    press('Escape');
    expect(screen.getAllByRole('dialog')).toHaveLength(1);
    await flush(STORY_DURATION);
    expect(screen.getByText('Caption a2')).toBeTruthy();
  });

  it('keeps the focus inside', async () => {
    await open('a1');
    expect(screen.getByRole('dialog').contains(document.activeElement)).toBe(
      true,
    );

    const close = screen.getByRole('button', { name: 'Close' });
    close.focus();
    press('Tab');
    expect(document.activeElement).toBe(
      screen.getByRole('button', { name: 'Previous' }),
    );
  });

  it('goes home when it was opened from a link', async () => {
    const { history } = await open('a1', { direct: true });
    press('Escape');

    expect(history.location.pathname).toBe('/home');
    expect(history).toHaveLength(1);
  });

  it('deletes an own story only after asking', async () => {
    const { history } = await open('o1');
    fireEvent.click(screen.getByRole('button', { name: 'Story options' }));
    fireEvent.click(screen.getByRole('button', { name: 'Delete story' }));
    expect(api.apiDeleteStory).not.toHaveBeenCalled();

    fireEvent.click(screen.getByRole('button', { name: 'Delete story' }));
    await flush();
    expect(api.apiDeleteStory).toHaveBeenCalledWith('o1');
    expect(history.location.pathname).toBe('/home');
  });

  it('shows the viewers of an own story only', async () => {
    await open('o1');
    fireEvent.click(screen.getByRole('button', { name: 'Seen by 0' }));
    await flush();
    expect(screen.getByText('Nobody has seen it yet')).toBeTruthy();
  });

  it('reports a story', async () => {
    api.apiReportStory.mockResolvedValue({});
    await open('a1');
    fireEvent.click(screen.getByRole('button', { name: 'Story options' }));
    fireEvent.click(screen.getByRole('button', { name: 'Report story' }));
    fireEvent.click(screen.getByRole('radio', { name: 'It is illegal' }));
    fireEvent.click(screen.getByRole('button', { name: 'Submit report' }));
    await flush();

    expect(api.apiReportStory).toHaveBeenCalledWith('a1', {
      category: 'legal',
      comment: '',
    });
    expect(screen.getByText(/^Thank you/)).toBeTruthy();
  });

  it('tells once that authors see who viewed their stories', async () => {
    localStorage.clear();
    await open('a1');
    await flush(STORY_DURATION);
    expect(api.apiViewStory).not.toHaveBeenCalled();

    fireEvent.click(screen.getByRole('button', { name: 'Got it' }));
    await flush(VIEW_DELAY);
    expect(api.apiViewStory).toHaveBeenCalledWith('a1');
    expect(localStorage.getItem('furstodon-stories-notice')).toBe('1');
  });

  it('shows text as text and refuses odd colours', async () => {
    api.apiGetStory.mockResolvedValue(
      makeStory('a1', {
        overlay_text: '<script>alert(1)</script>',
        overlay_text_color: 'url(https://example.com)',
      }),
    );
    await open('a1');

    const band = screen.getByText('<script>alert(1)</script>');
    expect(band.style.color).toBe('rgb(255, 255, 255)');
    expect(document.querySelector('script')).toBeNull();
  });
});
