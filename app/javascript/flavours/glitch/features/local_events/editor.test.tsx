import { IntlProvider } from 'react-intl';

import { MemoryRouter, Route } from 'react-router';

import { fireEvent, render, screen, waitFor } from '@testing-library/react';

import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import { IdentityContext } from '@/flavours/glitch/identity_context';
import { accountFactoryAPI } from '@/testing/factories';

import { LocalEventEditor } from './editor';

const api = vi.hoisted(() => ({
  apiCreateLocalEvent: vi.fn(),
  apiGetLocalEvent: vi.fn(),
  apiUpdateLocalEvent: vi.fn(),
}));

vi.mock('flavours/glitch/api/local_events', () => api);

// Keep the column chrome out of the way: it needs the full app store
vi.mock('flavours/glitch/components/column', () => ({
  Column: ({ children }: { children: React.ReactNode }) => (
    <div>{children}</div>
  ),
}));
vi.mock('flavours/glitch/components/column_header', () => ({
  ColumnHeader: () => null,
}));
vi.mock('@unhead/react/helmet', () => ({ Helmet: () => null }));

const makeEvent = (
  overrides: Partial<ApiLocalEventJSON> = {},
): ApiLocalEventJSON => ({
  id: '1',
  slug: 'mff',
  title: 'Midwest FurFest',
  short_tag: null,
  description: '',
  starts_at: '2026-12-24T17:30:00.000Z',
  ends_at: null,
  location: '',
  url: null,
  visibility: 'public',
  hidden: false,
  ended: false,
  interested_count: 0,
  going_count: 0,
  participants_count: 0,
  participation: null,
  created_at: '2026-12-01T10:00:00.000Z',
  updated_at: '2026-12-01T10:00:00.000Z',
  account: accountFactoryAPI({ id: '1' }),
  ...overrides,
});

const renderEditor = (path = '/events/new') =>
  render(
    <MemoryRouter initialEntries={[path]}>
      <IntlProvider locale='en'>
        <IdentityContext.Provider
          value={{
            signedIn: true,
            accountId: '1',
            disabledAccountId: undefined,
            permissions: 0,
          }}
        >
          <Route path={['/events/new', '/events/:slug/edit']}>
            <LocalEventEditor />
          </Route>
        </IdentityContext.Provider>
      </IntlProvider>
    </MemoryRouter>,
  );

const shortTagInput = () =>
  screen.getByRole<HTMLInputElement>('textbox', {
    name: 'Short name (e.g. MFF)',
  });

const fillRequiredFields = () => {
  fireEvent.change(screen.getByRole('textbox', { name: 'Title' }), {
    target: { value: 'Midwest FurFest' },
  });
  fireEvent.change(screen.getByLabelText('Starts'), {
    target: { value: '2026-12-24T18:30' },
  });
};

describe('LocalEventEditor short name', () => {
  beforeEach(() => {
    api.apiCreateLocalEvent.mockReset().mockResolvedValue(makeEvent());
    api.apiGetLocalEvent.mockReset();
    api.apiUpdateLocalEvent.mockReset().mockResolvedValue(makeEvent());
  });

  it('offers the field next to the title, limited to 12 characters, with a hint', () => {
    renderEditor();

    const input = shortTagInput();
    expect(input.maxLength).toBe(12);
    expect(input.required).toBe(false);

    const hint = document.getElementById(
      input.getAttribute('aria-describedby') ?? '',
    );
    expect(hint?.textContent).toContain('Recommended');
    expect(hint?.textContent).toContain('🔜 MFF');
  });

  it('sends the trimmed short name when creating an event', async () => {
    renderEditor();
    fillRequiredFields();
    fireEvent.change(shortTagInput(), { target: { value: '  MFF  ' } });

    fireEvent.click(screen.getByRole('button', { name: 'Save' }));

    await waitFor(() => {
      expect(api.apiCreateLocalEvent).toHaveBeenCalledWith(
        expect.objectContaining({ title: 'Midwest FurFest', short_tag: 'MFF' }),
      );
    });
  });

  it('sends null when the short name is left empty', async () => {
    renderEditor();
    fillRequiredFields();
    fireEvent.change(shortTagInput(), { target: { value: '   ' } });

    fireEvent.click(screen.getByRole('button', { name: 'Save' }));

    await waitFor(() => {
      expect(api.apiCreateLocalEvent).toHaveBeenCalledWith(
        expect.objectContaining({ short_tag: null }),
      );
    });
  });

  it('loads and updates the short name of an existing event', async () => {
    api.apiGetLocalEvent.mockResolvedValue(makeEvent({ short_tag: 'MFF' }));

    renderEditor('/events/mff/edit');

    await waitFor(() => {
      expect(shortTagInput().value).toBe('MFF');
    });

    fireEvent.change(shortTagInput(), { target: { value: 'MFF 26' } });
    fireEvent.click(screen.getByRole('button', { name: 'Save' }));

    await waitFor(() => {
      expect(api.apiUpdateLocalEvent).toHaveBeenCalledWith(
        'mff',
        expect.objectContaining({ short_tag: 'MFF 26' }),
      );
    });
  });
});
