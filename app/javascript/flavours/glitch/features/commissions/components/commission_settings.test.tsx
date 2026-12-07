import { AxiosError, AxiosHeaders } from 'axios';

import type * as AccountActions from '@/flavours/glitch/actions/accounts';
import type * as CommissionsApi from '@/flavours/glitch/api/commissions';
import type * as InitialState from '@/flavours/glitch/initial_state';
import type * as StoreModule from '@/flavours/glitch/store';
import { fireEvent, render, screen, waitFor } from '@/testing/rendering';

import { CommissionSettings } from './commission_settings';

const state = vi.hoisted(() => ({ commissionsEnabled: true }));

const api = vi.hoisted(() => ({
  apiGetCommission: vi.fn(),
  apiUpdateCommission: vi.fn(),
  apiClearCommission: vi.fn(),
}));

const dispatch = vi.hoisted(() => vi.fn());

vi.mock('flavours/glitch/api/commissions', async (importOriginal) => ({
  ...(await importOriginal<typeof CommissionsApi>()),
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
  get furstodonCommissionsEnabled() {
    return state.commissionsEnabled;
  },
}));

const settings = (
  commission: Partial<{
    status: string;
    note: string | null;
    url: string | null;
  }> = {},
  can_set = true,
) => ({
  commission: { status: 'hidden', note: null, url: null, ...commission },
  can_set,
  note_length_limit: 200,
  url_length_limit: 500,
});

const unprocessable = (message: string) =>
  new AxiosError('Unprocessable', '422', undefined, undefined, {
    status: 422,
    statusText: 'Unprocessable Entity',
    headers: {},
    config: { headers: new AxiosHeaders() },
    data: { error: message },
  });

describe('CommissionSettings', () => {
  beforeEach(() => {
    state.commissionsEnabled = true;
    Object.values(api).forEach((fn) => fn.mockReset());
    dispatch.mockReset();
  });

  it('loads the stored values, also while hidden', async () => {
    api.apiGetCommission.mockResolvedValue(
      settings({ note: 'Back in spring', url: 'https://example.com' }),
    );

    render(<CommissionSettings />);

    const select = await screen.findByLabelText<HTMLSelectElement>('Status');
    expect(select.value).toBe('hidden');
    expect(screen.getByLabelText<HTMLTextAreaElement>(/^Note/).value).toBe(
      'Back in spring',
    );
    expect(screen.getByLabelText<HTMLInputElement>(/^Link/).value).toBe(
      'https://example.com',
    );
  });

  it('saves the status, note and link and refreshes the account', async () => {
    api.apiGetCommission.mockResolvedValue(settings());
    api.apiUpdateCommission.mockResolvedValue(
      settings({
        status: 'open',
        note: 'Sketches',
        url: 'https://example.com',
      }),
    );

    render(<CommissionSettings />);

    fireEvent.change(await screen.findByLabelText('Status'), {
      target: { value: 'open' },
    });
    fireEvent.change(screen.getByLabelText(/^Note/), {
      target: { value: '  Sketches ' },
    });
    fireEvent.change(screen.getByLabelText(/^Link/), {
      target: { value: 'https://example.com' },
    });

    const note = screen.getByLabelText<HTMLTextAreaElement>(/^Note/);
    expect(note.maxLength).toBe(200);
    expect(screen.getByText(/\(8\/200\)/)).toBeTruthy();

    fireEvent.click(screen.getByRole('button', { name: 'Save' }));

    expect(await screen.findByText('Saved.')).toBeTruthy();
    expect(api.apiUpdateCommission).toHaveBeenCalledWith({
      status: 'open',
      note: 'Sketches',
      url: 'https://example.com',
    });
    expect(dispatch).toHaveBeenCalledWith({ type: 'FETCH_ACCOUNT', id: '123' });
  });

  it('shows the server explanation of a refused change', async () => {
    api.apiGetCommission.mockResolvedValue(settings());
    api.apiUpdateCommission.mockRejectedValue(
      unprocessable('The note cannot contain links.'),
    );

    render(<CommissionSettings />);

    fireEvent.change(await screen.findByLabelText(/^Note/), {
      target: { value: 'www.example.com' },
    });
    fireEvent.click(screen.getByRole('button', { name: 'Save' }));

    expect((await screen.findByRole('alert')).textContent).toBe(
      'The note cannot contain links.',
    );
    expect(dispatch).not.toHaveBeenCalled();
  });

  it('falls back to a generic error', async () => {
    api.apiGetCommission.mockResolvedValue(settings());
    api.apiUpdateCommission.mockRejectedValue(new Error('offline'));

    render(<CommissionSettings />);

    fireEvent.click(await screen.findByRole('button', { name: 'Save' }));

    expect((await screen.findByRole('alert')).textContent).toBe(
      'The commission status could not be saved.',
    );
  });

  it('is left out for users who may not set a status', async () => {
    api.apiGetCommission.mockResolvedValue(settings({}, false));

    const { container } = render(<CommissionSettings />);

    await waitFor(() => {
      expect(api.apiGetCommission).toHaveBeenCalled();
    });
    expect(container.innerHTML).toBe('');
  });

  it('does not even ask the server when switched off', () => {
    state.commissionsEnabled = false;

    const { container } = render(<CommissionSettings />);

    expect(container.innerHTML).toBe('');
    expect(api.apiGetCommission).not.toHaveBeenCalled();
  });
});
