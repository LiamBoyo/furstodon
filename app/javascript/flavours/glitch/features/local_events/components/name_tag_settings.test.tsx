import type * as AccountActions from '@/flavours/glitch/actions/accounts';
import type * as NameTagsApi from '@/flavours/glitch/api/name_tags';
import type * as InitialState from '@/flavours/glitch/initial_state';
import type * as StoreModule from '@/flavours/glitch/store';
import { fireEvent, render, screen, waitFor } from '@/testing/rendering';

import { NameTagSettings } from './name_tag_settings';

const state = vi.hoisted(() => ({ nameTagsEnabled: true }));

const api = vi.hoisted(() => ({
  apiGetNameTag: vi.fn(),
  apiSetCustomNameTag: vi.fn(),
  apiClearNameTag: vi.fn(),
  apiSetEventNameTag: vi.fn(),
}));

const dispatch = vi.hoisted(() => vi.fn());

vi.mock('flavours/glitch/api/name_tags', async (importOriginal) => ({
  ...(await importOriginal<typeof NameTagsApi>()),
  ...api,
}));
vi.mock('flavours/glitch/actions/accounts', async (importOriginal) => ({
  ...(await importOriginal<typeof AccountActions>()),
  fetchAccount: (id: string) => ({ type: 'FETCH_ACCOUNT', id }),
}));
vi.mock('flavours/glitch/identity_context', () => ({
  useIdentity: () => ({ signedIn: true, accountId: '123' }),
}));
vi.mock('flavours/glitch/store', async (importOriginal) => ({
  ...(await importOriginal<typeof StoreModule>()),
  useAppDispatch: () => dispatch,
}));
vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<typeof InitialState>()),
  get furstodonNameTagsEnabled() {
    return state.nameTagsEnabled;
  },
}));

const settings = (name_tag: unknown = null) => ({
  name_tag,
  can_set: true,
  text_length_limit: 20,
});

describe('NameTagSettings', () => {
  beforeEach(() => {
    state.nameTagsEnabled = true;
    Object.values(api).forEach((fn) => fn.mockReset());
    dispatch.mockReset();
  });

  it('shows the current tag and removes it', async () => {
    api.apiGetNameTag.mockResolvedValue(
      settings({
        text: 'MFF',
        source: 'event',
        local_event_id: '7',
        event_slug: 'mff',
        expires_at: '2030-12-05T10:00:00Z',
      }),
    );
    api.apiClearNameTag.mockResolvedValue(settings());

    render(<NameTagSettings />);

    expect(await screen.findByText('🔜 MFF')).toBeTruthy();
    expect(screen.getByText(/From an event/)).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: 'Remove' }));

    expect(await screen.findByText('You have no name tag.')).toBeTruthy();
    expect(dispatch).toHaveBeenCalledWith({ type: 'FETCH_ACCOUNT', id: '123' });
  });

  it('sets a custom tag with the length limit and an optional expiry', async () => {
    api.apiGetNameTag.mockResolvedValue(settings());
    api.apiSetCustomNameTag.mockResolvedValue(
      settings({
        text: 'Ask me',
        source: 'custom',
        local_event_id: null,
        event_slug: null,
        expires_at: null,
      }),
    );

    render(<NameTagSettings />);

    const input = await screen.findByRole<HTMLInputElement>('textbox', {
      name: /Your own tag/,
    });
    expect(input.maxLength).toBe(20);

    fireEvent.change(input, { target: { value: ' Ask me ' } });
    fireEvent.change(screen.getByLabelText(/Hide after/), {
      target: { value: '2030-12-31' },
    });
    fireEvent.click(screen.getByRole('button', { name: 'Save tag' }));

    expect(api.apiSetCustomNameTag).toHaveBeenCalledWith(
      'Ask me',
      new Date('2030-12-31T23:59:59').toISOString(),
    );
    expect(await screen.findByText('🔜 Ask me')).toBeTruthy();
    expect(input.value).toBe('');
  });

  it('sends no expiry when none is chosen', async () => {
    api.apiGetNameTag.mockResolvedValue(settings());
    api.apiSetCustomNameTag.mockResolvedValue(settings());

    render(<NameTagSettings />);

    fireEvent.change(
      await screen.findByRole('textbox', { name: /Your own tag/ }),
      {
        target: { value: 'Hi' },
      },
    );
    fireEvent.click(screen.getByRole('button', { name: 'Save tag' }));

    expect(api.apiSetCustomNameTag).toHaveBeenCalledWith('Hi', null);
  });

  it('shows the server error', async () => {
    api.apiGetNameTag.mockResolvedValue(settings());
    api.apiSetCustomNameTag.mockRejectedValue(
      Object.assign(new Error('422'), {
        isAxiosError: true,
        response: { data: { error: 'Too long.' } },
      }),
    );

    render(<NameTagSettings />);

    fireEvent.change(
      await screen.findByRole('textbox', { name: /Your own tag/ }),
      {
        target: { value: 'Hi' },
      },
    );
    fireEvent.click(screen.getByRole('button', { name: 'Save tag' }));

    expect((await screen.findByRole('alert')).textContent).toBe('Too long.');
  });

  it('renders nothing when the user may not set a tag', () => {
    state.nameTagsEnabled = false;

    const { container } = render(<NameTagSettings />);

    expect(container.innerHTML).toBe('');
    expect(api.apiGetNameTag).not.toHaveBeenCalled();
  });

  it('keeps the save button disabled for blank text', async () => {
    api.apiGetNameTag.mockResolvedValue(settings());

    render(<NameTagSettings />);

    await waitFor(() => {
      expect(
        screen
          .getByRole<HTMLButtonElement>('button', { name: 'Save tag' })
          .hasAttribute('disabled'),
      ).toBe(true);
    });
  });
});
