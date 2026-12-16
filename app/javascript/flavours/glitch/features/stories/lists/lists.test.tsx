import { accountFactoryAPI } from '@/testing/factories';
import { fireEvent, render, screen, waitFor } from '@/testing/rendering';

import { StoryLists } from '.';

const api = vi.hoisted(() => ({
  apiAddToStoryList: vi.fn(),
  apiGetCloseFriendCandidates: vi.fn(),
  apiGetStoryList: vi.fn(),
  apiRemoveFromStoryList: vi.fn(),
  apiSearchLocalAccounts: vi.fn(),
}));

vi.mock('flavours/glitch/api/stories', () => api);
vi.mock('flavours/glitch/components/column', () => ({
  Column: ({ children }: { children: React.ReactNode }) => (
    <div>{children}</div>
  ),
}));
vi.mock('flavours/glitch/components/column_header', () => ({
  ColumnHeader: () => null,
}));
vi.mock('@unhead/react/helmet', () => ({ Helmet: () => null }));

const account = (id: string) =>
  accountFactoryAPI({ id, acct: id, display_name: id });

describe('StoryLists', () => {
  beforeEach(() => {
    Object.values(api).forEach((fn) => fn.mockReset());
    api.apiGetStoryList.mockResolvedValue({
      limit: 150,
      accounts: [
        { account: account('ann'), following: true },
        { account: account('bea'), following: false },
      ],
    });
    api.apiGetCloseFriendCandidates.mockResolvedValue([account('cat')]);
  });

  it('counts the list and marks who no longer follows', async () => {
    render(<StoryLists />);

    expect(await screen.findByText('2 / 150')).toBeTruthy();
    expect(screen.getAllByText('No longer follows you')).toHaveLength(1);
  });

  it('adds a follower and removes an account', async () => {
    api.apiAddToStoryList.mockResolvedValue({
      account: account('cat'),
      following: true,
    });
    api.apiRemoveFromStoryList.mockResolvedValue({});
    render(<StoryLists />);

    fireEvent.click(await screen.findByRole('button', { name: /@cat/ }));
    expect(await screen.findByText('3 / 150')).toBeTruthy();
    expect(api.apiAddToStoryList).toHaveBeenCalledWith('close_friends', 'cat');

    const remove = screen.getAllByRole('button', { name: 'Remove' })[0];
    if (remove) fireEvent.click(remove);
    expect(await screen.findByText('2 / 150')).toBeTruthy();
    expect(api.apiRemoveFromStoryList).toHaveBeenCalledWith(
      'close_friends',
      'cat',
    );
  });

  it('switches to the hidden list, without the follower label', async () => {
    render(<StoryLists />);
    await screen.findByText('2 / 150');
    fireEvent.click(screen.getByRole('button', { name: 'Hidden from' }));

    await waitFor(() => {
      expect(api.apiGetStoryList).toHaveBeenCalledWith('hidden');
    });
    expect(await screen.findByText('2 / 150')).toBeTruthy();
    expect(screen.queryByText('No longer follows you')).toBeNull();
    expect(screen.getByText(/takes them off your close friends/)).toBeTruthy();
  });
});
