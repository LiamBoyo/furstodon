// Furstodon: an event's URL, as a link only when it is http(s)

import { safeEventUrl } from '../utils';

export const EventUrl: React.FC<{ url: string }> = ({ url }) => {
  const href = safeEventUrl(url);

  if (!href) return <span>{url}</span>;

  return (
    <a href={href} target='_blank' rel='noopener nofollow noreferrer'>
      {url}
    </a>
  );
};
