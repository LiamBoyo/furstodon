// Furstodon: the routes where the "Upcoming events" card may appear in the
// free third column: the main views (timelines, Explore, notifications,
// bookmarks, favourites). It is a list of what is allowed, so any other page,
// such as the events pages, profiles and posts, never gets the card.

const UPCOMING_EVENTS_PATHS = new Set([
  // Home
  '/home',
  '/timelines/home',
  // Local and federated timelines
  '/public',
  '/public/local',
  // Explore and its tabs
  '/explore',
  '/explore/posts',
  '/explore/tags',
  '/explore/links',
  '/explore/suggestions',
  // Notifications, bookmarks, favourites
  '/notifications',
  '/bookmarks',
  '/favourites',
]);

/** Whether the "Upcoming events" card may be shown on this path */
export const isUpcomingEventsRoute = (pathname: string) =>
  UPCOMING_EVENTS_PATHS.has(
    pathname.length > 1 ? pathname.replace(/\/+$/, '') : pathname,
  );
