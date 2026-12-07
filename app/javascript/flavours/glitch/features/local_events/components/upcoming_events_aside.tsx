// Furstodon: decides whether the "Upcoming events" card is shown in the
// third column of the single-column layout: only on /home, only for
// signed-in users, only on screens wide enough for three columns, and only
// when local events are switched on (meta.furstodon_events).

import { useRouteMatch } from 'react-router';

import { useBreakpoint } from 'flavours/glitch/features/ui/hooks/useBreakpoint';
import { useIdentity } from 'flavours/glitch/identity_context';
import { furstodonEventsEnabled } from 'flavours/glitch/initial_state';

import { UpcomingEventsCard } from './upcoming_events_card';

const HOME_PATHS = ['/home', '/timelines/home'];

export const UpcomingEventsAside: React.FC<{ className?: string }> = ({
  className,
}) => {
  const { signedIn } = useIdentity();
  // true below the "full" breakpoint, where the third column is too narrow
  const isNarrow = useBreakpoint('full');
  const isHome = !!useRouteMatch({ path: HOME_PATHS, exact: true });

  if (!furstodonEventsEnabled || !signedIn || isNarrow || !isHome) {
    return null;
  }

  return (
    <aside className={className}>
      <UpcomingEventsCard />
    </aside>
  );
};
