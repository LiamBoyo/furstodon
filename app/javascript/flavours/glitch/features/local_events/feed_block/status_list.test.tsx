// Furstodon: the events block inside the real StatusList and ScrollableList,
// with posts stubbed out: its place, its own list article, and j/k focus.

import { List } from 'immutable';
import { Provider } from 'react-redux';

import { act } from '@testing-library/react';

import type { ApiLocalEventJSON } from '@/flavours/glitch/api_types/local_events';
import StatusList from '@/flavours/glitch/components/status_list';
import { focusItemSibling } from '@/flavours/glitch/features/ui/util/focusUtils';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import { resetFeedBlockEvents } from './events_feed_block';
import { resetFeedBlockAnchors } from './insert';
import { resetFeedBlockSession } from './visibility';

const api = vi.hoisted(() => ({ apiGetLocalEvents: vi.fn() }));

vi.mock('flavours/glitch/api/local_events', () => api);

vi.mock('flavours/glitch/initial_state', async (importOriginal) => ({
  ...(await importOriginal<object>()),
  furstodonEventsEnabled: true,
}));

vi.mock('flavours/glitch/components/status', () => ({
  Status: ({ id }: { id: string }) => (
    <div className='status focusable' tabIndex={-1} data-testid={id}>
      {id}
    </div>
  ),
}));

class FakeIntersectionObserver {
  observe() {
    return undefined;
  }
  unobserve() {
    return undefined;
  }
  disconnect() {
    return undefined;
  }
}

// Only what StatusList, ScrollableList and the article containers read
const fakeStore = {
  getState: () => ({
    dropdownMenu: { scrollKey: null },
    getIn: () => undefined,
  }),
  subscribe: () => () => undefined,
  dispatch: vi.fn(),
};

const event: ApiLocalEventJSON = {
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
  account: accountFactoryAPI(),
  followed_attending: null,
};

const ids = (count: number) =>
  List(Array.from({ length: count }, (_, i) => `post-${i + 1}`));

const renderList = (statusIds: List<string>, timelineId = 'home') =>
  render(
    <Provider store={fakeStore as never}>
      <StatusList
        statusIds={statusIds}
        timelineId={timelineId}
        scrollKey={`${timelineId}_timeline`}
        onLoadMore={vi.fn()}
      />
    </Provider>,
  );

const listItems = () =>
  Array.from(document.querySelectorAll<HTMLElement>('.item-list > *'));

describe('StatusList with the events block', () => {
  beforeAll(() => {
    vi.stubGlobal('IntersectionObserver', FakeIntersectionObserver);
    Element.prototype.scrollIntoView = vi.fn();
  });

  beforeEach(() => {
    window.localStorage.clear();
    resetFeedBlockSession();
    resetFeedBlockEvents();
    resetFeedBlockAnchors();
    api.apiGetLocalEvents.mockReset().mockResolvedValue([event]);
  });

  it('puts the block in its own article after the twelfth of 40 posts', async () => {
    renderList(ids(40));
    await screen.findByText('Midwest FurFest');

    const items = listItems();
    expect(items).toHaveLength(41);
    expect(items[11]?.textContent).toBe('post-12');
    expect(items[12]?.querySelector('[role="region"]')).not.toBeNull();
    expect(items[13]?.textContent).toBe('post-13');
    expect(items[12]?.getAttribute('aria-posinset')).toBe('13');
    expect(items[12]?.getAttribute('aria-setsize')).toBe('41');
  });

  it('is there in the very first render of the first page, with its fixed box', () => {
    api.apiGetLocalEvents.mockReturnValue(new Promise(() => undefined));

    renderList(ids(20));

    const region = listItems()[12]?.querySelector('.events-feed-block');
    expect(region?.getAttribute('aria-busy')).toBe('true');
  });

  it('keeps the same block element when the events arrive', async () => {
    let resolve: (events: ApiLocalEventJSON[]) => void = () => undefined;
    api.apiGetLocalEvents.mockReturnValue(
      new Promise((_resolve) => {
        resolve = _resolve;
      }),
    );

    renderList(ids(20));
    const loading = listItems()[12]?.querySelector('.events-feed-block');

    await act(async () => {
      resolve([event]);
      await Promise.resolve();
    });

    expect(listItems()[12]?.querySelector('.events-feed-block')).toBe(loading);
    expect(listItems()).toHaveLength(21);
  });

  it('moves j/k focus from post to block to post', async () => {
    renderList(ids(40));
    await screen.findByText('Midwest FurFest');

    screen.getByTestId('post-12').focus();
    act(() => {
      focusItemSibling(11, 1);
    });
    expect(document.activeElement).toBe(
      screen.getByRole('region', { name: 'Upcoming events' }),
    );

    act(() => {
      focusItemSibling(12, 1);
    });
    expect(document.activeElement).toBe(screen.getByTestId('post-13'));
  });

  it('leaves an empty article that j/k skips when there are no events', async () => {
    api.apiGetLocalEvents.mockResolvedValue([]);

    renderList(ids(40));
    await act(() => Promise.resolve());

    expect(listItems()[12]?.matches(':empty')).toBe(true);

    screen.getByTestId('post-12').focus();
    act(() => {
      focusItemSibling(11, 1);
    });
    expect(document.activeElement).toBe(screen.getByTestId('post-13'));
  });

  it('is on the local and federated timelines too', () => {
    renderList(ids(40), 'public');

    expect(listItems()).toHaveLength(41);
    expect(api.apiGetLocalEvents).toHaveBeenCalled();
  });

  it('is not on other lists, such as hashtags', () => {
    renderList(ids(40), 'hashtag:furry');

    expect(listItems()).toHaveLength(40);
    expect(api.apiGetLocalEvents).not.toHaveBeenCalled();
  });
});
