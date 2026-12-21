// Furstodon: helpers for local events

import type { IntlShape } from 'react-intl';

import type { ApiLocalEventJSON } from 'flavours/glitch/api_types/local_events';

export const eventPath = (slug: string) =>
  `/events/${encodeURIComponent(slug)}`;

const SAFE_URL = /^https?:\/\//i;

/**
 * The event's URL when it may be used as a link target (http or https),
 * null otherwise; anything else must only be shown as text.
 */
export const safeEventUrl = (url: string | null | undefined) =>
  url && SAFE_URL.test(url) ? url : null;

const pad = (n: number) => n.toString().padStart(2, '0');

/**
 * An ISO timestamp as the value of an <input type="datetime-local">,
 * in the browser's time zone ("2026-12-24T18:30").
 */
export const toDateTimeLocalValue = (iso: string | null | undefined) => {
  if (!iso) return '';

  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';

  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
};

/**
 * The value of an <input type="datetime-local"> (local time) as an ISO
 * timestamp in UTC, or null when empty or invalid.
 */
export const fromDateTimeLocalValue = (value: string) => {
  if (!value) return null;

  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return null;

  return date.toISOString();
};

const DATE_TIME: Intl.DateTimeFormatOptions = {
  year: 'numeric',
  month: 'short',
  day: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
};

const TIME: Intl.DateTimeFormatOptions = {
  hour: '2-digit',
  minute: '2-digit',
};

const sameDay = (a: Date, b: Date) =>
  a.getFullYear() === b.getFullYear() &&
  a.getMonth() === b.getMonth() &&
  a.getDate() === b.getDate();

/** "Dec 24, 2026, 18:30 – 22:00" or "Dec 24, 2026, 18:30 – Dec 26, 2026, 12:00" */
export const formatEventDates = (
  intl: IntlShape,
  event: Pick<ApiLocalEventJSON, 'starts_at' | 'ends_at'>,
) => {
  const start = new Date(event.starts_at);
  const startText = intl.formatDate(start, DATE_TIME);

  if (!event.ends_at) return startText;

  const end = new Date(event.ends_at);
  const endText = intl.formatDate(end, sameDay(start, end) ? TIME : DATE_TIME);

  return `${startText} – ${endText}`;
};

/** "18:30" (or "6:30 PM"), the start time alone in the user's locale */
export const formatEventTime = (intl: IntlShape, iso: string) =>
  intl.formatTime(new Date(iso), TIME);

/** "Dec 24, 18:30", short form for the sidebar card */
export const formatEventStart = (intl: IntlShape, iso: string) =>
  intl.formatDate(new Date(iso), {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
