import { IntlProvider } from 'react-intl';

import { Router } from 'react-router';

import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { AxiosError } from 'axios';
import type { AxiosResponse } from 'axios';
import { createMemoryHistory } from 'history';

import { accountFactoryAPI } from '@/testing/factories';

import { makeStory, makeTray } from '../test_helpers';
import { resetStoryTray } from '../tray_store';

import { StoryEditor } from '.';

const api = vi.hoisted(() => ({
  apiGetStoryTray: vi.fn(),
  apiCreateStory: vi.fn(),
  apiGetCloseFriendsSummary: vi.fn(),
  apiSearchLocalAccounts: vi.fn(),
}));
const dispatch = vi.hoisted(() => vi.fn());

vi.mock('flavours/glitch/api/stories', () => api);
vi.mock('flavours/glitch/store', async (importOriginal) => ({
  ...(await importOriginal<object>()),
  useAppDispatch: () => dispatch,
}));
// Keep the column chrome and the emoji picker out of the way: they need the
// full app store
vi.mock('flavours/glitch/components/column', () => ({
  Column: ({ children }: { children: React.ReactNode }) => (
    <div>{children}</div>
  ),
}));
vi.mock('flavours/glitch/components/column_header', () => ({
  ColumnHeader: () => null,
}));
vi.mock('@/flavours/glitch/components/emoji/picker', () => ({
  EmojiPickerButton: () => null,
  emojiToString: () => '',
}));
vi.mock('@unhead/react/helmet', () => ({ Helmet: () => null }));

const renderEditor = () => {
  const history = createMemoryHistory({ initialEntries: ['/stories/new'] });
  render(
    <Router history={history}>
      <IntlProvider locale='en'>
        <StoryEditor />
      </IntlProvider>
    </Router>,
  );
  return history;
};

const click = (name: string | RegExp) => {
  fireEvent.click(screen.getByRole('button', { name }));
};

const writeText = (text = 'Hello') => {
  click('Text only');
  fireEvent.change(screen.getByRole('textbox', { name: 'Text' }), {
    target: { value: text },
  });
};

const failure = (
  status: number,
  data: unknown = {},
  headers: Record<string, string> = {},
) =>
  new AxiosError('failed', undefined, undefined, undefined, {
    status,
    data,
    headers,
  } as unknown as AxiosResponse);

const sentForm = () => api.apiCreateStory.mock.calls[0]?.[0] as FormData;

const pickFile = (file: File) => {
  fireEvent.change(screen.getByLabelText('Choose a picture'), {
    target: { files: [file] },
  });
};

describe('StoryEditor', () => {
  beforeEach(() => {
    dispatch.mockReset();
    Object.values(api).forEach((fn) => fn.mockReset());
    api.apiGetStoryTray.mockResolvedValue(makeTray());
    api.apiCreateStory.mockResolvedValue({
      story: makeStory('n1'),
      remaining: 7,
    });
    resetStoryTray(makeTray());
    URL.createObjectURL = vi.fn(() => 'blob:preview');
    URL.revokeObjectURL = vi.fn();
  });

  it('posts a text story, tells what is left and goes home', async () => {
    const history = renderEditor();
    writeText();
    click('Post story');

    await waitFor(() => {
      expect(history.location.pathname).toBe('/home');
    });
    expect(Object.fromEntries(sentForm())).toMatchObject({
      kind: 'text',
      visibility: 'followers',
      caption: 'Hello',
      background_angle: '135',
    });
    expect(sentForm().has('overlay_text')).toBe(false);
    expect(dispatch).toHaveBeenCalledWith(
      expect.objectContaining({
        payload: { message: 'Story posted. You can post 7 more today.' },
      }),
    );
    expect(api.apiGetStoryTray).toHaveBeenCalled();
  });

  it('posts a picture with its description', async () => {
    renderEditor();
    click('Picture');
    expect(
      screen.getByRole<HTMLButtonElement>('button', { name: 'Post story' })
        .disabled,
    ).toBe(true);

    pickFile(new File(['x'], 'a.png', { type: 'image/png' }));
    fireEvent.change(screen.getByRole('textbox', { name: /^Describe/ }), {
      target: { value: 'A fox' },
    });
    expect(screen.getByAltText('A fox')).toBeTruthy();
    click('Post story');

    await waitFor(() => {
      expect(api.apiCreateStory).toHaveBeenCalled();
    });
    expect((sentForm().get('image') as File).name).toBe('a.png');
    expect(sentForm().get('description')).toBe('A fox');
  });

  it('refuses other kinds of files', () => {
    renderEditor();
    click('Picture');
    pickFile(new File(['x'], 'a.heic', { type: 'image/heic' }));

    expect(screen.getByRole('alert').textContent).toMatch(/not supported/);
  });

  it('warns when no close friend would see the story', async () => {
    api.apiGetCloseFriendsSummary.mockResolvedValue({
      count: 1,
      following_count: 0,
      limit: 150,
    });
    renderEditor();
    writeText();
    fireEvent.click(screen.getByRole('radio', { name: 'Close friends' }));
    click('Post story');

    expect(await screen.findByText(/^Nobody would see/)).toBeTruthy();
    expect(api.apiCreateStory).not.toHaveBeenCalled();

    click('Post anyway');
    await waitFor(() => {
      expect(api.apiCreateStory).toHaveBeenCalledTimes(1);
    });
  });

  it('can be stopped while sending, and keeps what was typed', async () => {
    let signal: AbortSignal | undefined;
    api.apiCreateStory.mockImplementation(
      (_form: FormData, options: { signal: AbortSignal }) => {
        signal = options.signal;
        return new Promise((_resolve, reject) => {
          options.signal.addEventListener('abort', () => {
            reject(new Error('canceled'));
          });
        });
      },
    );
    renderEditor();
    writeText();
    click('Post story');

    expect(
      screen.getByRole<HTMLButtonElement>('button', { name: 'Post story' })
        .disabled,
    ).toBe(true);
    click('Cancel');
    expect(signal?.aborted).toBe(true);

    await waitFor(() => {
      expect(screen.queryByRole('button', { name: 'Cancel' })).toBeNull();
    });
    expect(screen.queryByRole('alert')).toBeNull();
    expect(
      screen.getByRole<HTMLTextAreaElement>('textbox', { name: 'Text' }).value,
    ).toBe('Hello');
  });

  it.each([
    [failure(403), /cannot post stories/],
    [
      failure(429, {}, { 'x-ratelimit-reset': '2026-12-17T00:00:00.000Z' }),
      /daily limit. You can post again from/,
    ],
    [
      failure(422, {
        error: 'Validation failed',
        details: { tags: [{ description: 'x' }] },
      }),
      /Not every tagged account/,
    ],
    [failure(500), /Something went wrong/],
  ])('explains what went wrong', async (error, message) => {
    api.apiCreateStory.mockRejectedValue(error);
    const history = renderEditor();
    writeText();
    click('Post story');

    expect((await screen.findByRole('alert')).textContent).toMatch(message);
    expect(history.location.pathname).toBe('/stories/new');
  });

  it('leaves public out for accounts that are not verified', () => {
    resetStoryTray(makeTray({ own: { can_post_public: false } }));
    renderEditor();
    click('Text only');

    expect(
      screen.getByRole<HTMLInputElement>('radio', { name: /^Public/ }).disabled,
    ).toBe(true);
  });

  it('tags accounts of this server', async () => {
    api.apiSearchLocalAccounts.mockResolvedValue([
      accountFactoryAPI({ id: '9', acct: 'bea', display_name: 'Bea' }),
    ]);
    renderEditor();
    writeText();
    fireEvent.change(screen.getByRole('textbox', { name: /^Tag people/ }), {
      target: { value: 'be' },
    });
    fireEvent.click(await screen.findByRole('button', { name: /@bea/ }));
    click('Post story');

    await waitFor(() => {
      expect(api.apiCreateStory).toHaveBeenCalled();
    });
    expect(sentForm().getAll('tag_account_ids[]')).toEqual(['9']);
  });
});
