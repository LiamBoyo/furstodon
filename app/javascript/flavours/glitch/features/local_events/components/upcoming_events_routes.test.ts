import { isUpcomingEventsRoute } from './upcoming_events_routes';

describe('isUpcomingEventsRoute', () => {
  it.each([
    '/home',
    '/timelines/home',
    '/public',
    '/public/local',
    '/explore',
    '/explore/posts',
    '/explore/tags',
    '/explore/links',
    '/explore/suggestions',
    '/notifications',
    '/bookmarks',
    '/favourites',
  ])('shows the card on %s', (path) => {
    expect(isUpcomingEventsRoute(path)).toBe(true);
  });

  it('ignores a trailing slash', () => {
    expect(isUpcomingEventsRoute('/home/')).toBe(true);
    expect(isUpcomingEventsRoute('/public/local/')).toBe(true);
  });

  it.each([
    // Events pages
    '/events',
    '/events/new',
    '/events/mff',
    '/events/mff/edit',
    // Profiles
    '/@fox',
    '/@fox@example.com',
    '/@fox/with_replies',
    '/@fox/media',
    '/@fox/followers',
    '/accounts/1',
    // Posts
    '/@fox/109876543210',
    '/@fox/109876543210/reblogs',
    '/statuses/109876543210',
    // Other pages
    '/',
    '/public/remote',
    '/notifications/requests',
    '/tags/furry',
    '/lists/1',
    '/search',
    '/publish',
    '/deck/home',
    '/homepage',
    '/explore-more',
  ])('leaves the card out on %s', (path) => {
    expect(isUpcomingEventsRoute(path)).toBe(false);
  });
});
