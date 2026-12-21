import type * as InitialState from '@/flavours/glitch/initial_state';
import { fireEvent, render, screen, waitFor } from '@/testing/rendering';

import { ProfileEventsSettings } from './profile_events_settings';

const state = vi.hoisted(() => ({ eventsEnabled: true }));

const api = vi.hoisted(() => ({
  apiGetLocalEventProfileSettings: vi.fn(),
  apiUpdateLocalEventProfileSettings: vi.fn(),
}));

vi.mock('flavours/glitch/api/local_events', () => api);

vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<typeof InitialState>()),
  get furstodonEventsEnabled() {
    return state.eventsEnabled;
  },
}));

const toggle = () =>
  screen.findByRole<HTMLInputElement>('checkbox', {
    name: /Show events on my profile/,
  });

describe('ProfileEventsSettings', () => {
  beforeEach(() => {
    state.eventsEnabled = true;
    api.apiGetLocalEventProfileSettings.mockReset();
    api.apiUpdateLocalEventProfileSettings.mockReset();
  });

  it('shows the current setting and turns it off', async () => {
    api.apiGetLocalEventProfileSettings.mockResolvedValue({
      show_on_profile: true,
    });
    api.apiUpdateLocalEventProfileSettings.mockResolvedValue({
      show_on_profile: false,
    });

    render(<ProfileEventsSettings />);

    const checkbox = await toggle();
    expect(checkbox.checked).toBe(true);

    fireEvent.click(checkbox);

    expect(api.apiUpdateLocalEventProfileSettings).toHaveBeenCalledWith({
      show_on_profile: false,
    });
    await waitFor(() => {
      expect(checkbox.checked).toBe(false);
    });
  });

  it('keeps the previous state when saving fails', async () => {
    api.apiGetLocalEventProfileSettings.mockResolvedValue({
      show_on_profile: true,
    });
    api.apiUpdateLocalEventProfileSettings.mockRejectedValue(new Error('500'));

    render(<ProfileEventsSettings />);

    const checkbox = await toggle();
    fireEvent.click(checkbox);

    await waitFor(() => {
      expect(checkbox.disabled).toBe(false);
    });
    expect(checkbox.checked).toBe(true);
  });

  it('renders nothing when events are switched off', () => {
    state.eventsEnabled = false;

    const { container } = render(<ProfileEventsSettings />);

    expect(container.innerHTML).toBe('');
    expect(api.apiGetLocalEventProfileSettings).not.toHaveBeenCalled();
  });
});
