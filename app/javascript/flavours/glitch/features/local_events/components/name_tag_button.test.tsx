import type * as AccountActions from '@/flavours/glitch/actions/accounts';
import type * as NameTagsApi from '@/flavours/glitch/api/name_tags';
import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import type * as InitialState from '@/flavours/glitch/initial_state';
import type * as StoreModule from '@/flavours/glitch/store';
import { accountFactoryAPI } from '@/testing/factories';
import { fireEvent, render, screen, waitFor } from '@/testing/rendering';

import { NameTagButton } from './name_tag_button';

const state = vi.hoisted(() => ({ nameTagsEnabled: true }));

const api = vi.hoisted(() => ({
  apiSetEventNameTag: vi.fn(),
  apiClearNameTag: vi.fn(),
  apiGetLocalEvent: vi.fn(),
}));

const dispatch = vi.hoisted(() => vi.fn());

vi.mock('flavours/glitch/api/name_tags', async (importOriginal) => ({
  ...(await importOriginal<typeof NameTagsApi>()),
  apiSetEventNameTag: api.apiSetEventNameTag,
  apiClearNameTag: api.apiClearNameTag,
}));
vi.mock('flavours/glitch/api/local_events', () => ({
  apiGetLocalEvent: api.apiGetLocalEvent,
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

const makeEvent = (
  overrides: Partial<ApiLocalEventJSON> = {},
): ApiLocalEventJSON => ({
  id: '7',
  slug: 'mff',
  title: 'Midwest FurFest',
  short_tag: 'MFF',
  description: '',
  starts_at: '2030-12-01T10:00:00Z',
  ends_at: null,
  location: '',
  url: null,
  visibility: 'public',
  hidden: false,
  ended: false,
  interested_count: 1,
  going_count: 0,
  participants_count: 1,
  participation: 'interested',
  created_at: '2030-01-01T00:00:00Z',
  updated_at: '2030-01-01T00:00:00Z',
  account: accountFactoryAPI(),
  name_tag_text: 'MFF',
  in_my_name_tag: false,
  ...overrides,
});

describe('NameTagButton', () => {
  beforeEach(() => {
    state.nameTagsEnabled = true;
    api.apiSetEventNameTag.mockReset();
    api.apiClearNameTag.mockReset();
    api.apiGetLocalEvent.mockReset();
    dispatch.mockReset();
  });

  it('shows the event in the name and refreshes the own account', async () => {
    const updated = makeEvent({ in_my_name_tag: true });
    api.apiSetEventNameTag.mockResolvedValue({});
    api.apiGetLocalEvent.mockResolvedValue(updated);
    const onUpdated = vi.fn();

    render(<NameTagButton event={makeEvent()} onUpdated={onUpdated} />);

    expect(screen.getByText('🔜 MFF')).toBeTruthy();
    fireEvent.click(screen.getByRole('button', { name: 'Show in my name' }));

    expect(api.apiSetEventNameTag).toHaveBeenCalledWith('7');
    await waitFor(() => {
      expect(onUpdated).toHaveBeenCalledWith(updated);
    });
    expect(dispatch).toHaveBeenCalledWith({ type: 'FETCH_ACCOUNT', id: '123' });
  });

  it('removes the tag when the event is already shown', async () => {
    api.apiClearNameTag.mockResolvedValue({});
    api.apiGetLocalEvent.mockResolvedValue(makeEvent());

    render(
      <NameTagButton
        event={makeEvent({ in_my_name_tag: true })}
        onUpdated={vi.fn()}
      />,
    );

    const button = screen.getByRole('button', { name: 'Remove from my name' });
    expect(button.getAttribute('aria-pressed')).toBe('true');

    fireEvent.click(button);

    await waitFor(() => {
      expect(api.apiClearNameTag).toHaveBeenCalled();
    });
  });

  it('cannot use a private event without a short tag', () => {
    render(
      <NameTagButton
        event={makeEvent({ visibility: 'private', name_tag_text: null })}
        onUpdated={vi.fn()}
      />,
    );

    expect(
      screen
        .getByRole<HTMLButtonElement>('button', { name: 'Show in my name' })
        .hasAttribute('disabled'),
    ).toBe(true);
    expect(screen.getByText(/has not set a short name/)).toBeTruthy();
    expect(screen.queryByText(/Midwest/)).toBeNull();
  });

  it('shows the server error', async () => {
    api.apiSetEventNameTag.mockRejectedValue(
      Object.assign(new Error('422'), {
        isAxiosError: true,
        response: { data: { error: 'Mark the event first.' } },
      }),
    );

    render(<NameTagButton event={makeEvent()} onUpdated={vi.fn()} />);
    fireEvent.click(screen.getByRole('button', { name: 'Show in my name' }));

    expect((await screen.findByRole('alert')).textContent).toBe(
      'Mark the event first.',
    );
  });

  it('is only offered once the event is marked', () => {
    const { container } = render(
      <NameTagButton
        event={makeEvent({ participation: null })}
        onUpdated={vi.fn()}
      />,
    );

    expect(container.innerHTML).toBe('');
  });

  it('is not offered when name tags are off for the user', () => {
    state.nameTagsEnabled = false;

    const { container } = render(
      <NameTagButton event={makeEvent()} onUpdated={vi.fn()} />,
    );

    expect(container.innerHTML).toBe('');
  });
});
