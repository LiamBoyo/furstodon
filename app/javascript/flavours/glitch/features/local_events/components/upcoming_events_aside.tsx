// Furstodon: decides whether the "Upcoming events" card is shown in the
// third column of the single-column layout: only on the main views (see
// ./upcoming_events_routes.ts), only for signed-in users, only on screens
// wide enough for three columns, and only when local events are switched on
// (meta.furstodon_events).

import { useLocation } from 'react-router';

import { useBreakpoint } from 'flavours/glitch/features/ui/hooks/useBreakpoint';
import { useIdentity } from 'flavours/glitch/identity_context';
import { furstodonEventsEnabled } from 'flavours/glitch/initial_state';

import { UpcomingEventsCard } from './upcoming_events_card';
import { isUpcomingEventsRoute } from './upcoming_events_routes';

export const UpcomingEventsAside: React.FC<{ className?: string }> = ({
  className,
}) => {
  const { signedIn } = useIdentity();
  // true below the "full" breakpoint, where the third column is too narrow
  const isNarrow = useBreakpoint('full');
  const { pathname } = useLocation();

  if (
    !furstodonEventsEnabled ||
    !signedIn ||
    isNarrow ||
    !isUpcomingEventsRoute(pathname)
  ) {
    return null;
  }

  return (
    <aside className={className}>
      <UpcomingEventsCard />
    </aside>
  );
};
