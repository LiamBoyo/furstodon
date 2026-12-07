import { createIntl } from 'react-intl';

import {
  eventPath,
  formatEventDates,
  fromDateTimeLocalValue,
  safeEventUrl,
  toDateTimeLocalValue,
} from './utils';

describe('local events utils', () => {
  it('round-trips datetime-local values through ISO timestamps', () => {
    const iso = fromDateTimeLocalValue('2026-12-24T18:30');

    expect(iso).not.toBeNull();
    expect(toDateTimeLocalValue(iso)).toBe('2026-12-24T18:30');
  });

  it('treats empty or invalid values as missing', () => {
    expect(fromDateTimeLocalValue('')).toBeNull();
    expect(fromDateTimeLocalValue('not a date')).toBeNull();
    expect(toDateTimeLocalValue(null)).toBe('');
    expect(toDateTimeLocalValue('garbage')).toBe('');
  });

  it('only allows http(s) URLs as link targets', () => {
    expect(safeEventUrl('https://example.com/meet')).toBe(
      'https://example.com/meet',
    );
    expect(safeEventUrl('http://example.com/meet')).toBe(
      'http://example.com/meet',
    );
    expect(safeEventUrl('HTTPS://example.com/')).toBe('HTTPS://example.com/');

    expect(safeEventUrl('javascript:alert(1)')).toBeNull();
    expect(safeEventUrl('JavaScript:alert(1)')).toBeNull();
    expect(safeEventUrl(' https://example.com/')).toBeNull();
    expect(safeEventUrl('data:text/html,<script>alert(1)</script>')).toBeNull();
    expect(safeEventUrl('//example.com/meet')).toBeNull();
    expect(safeEventUrl('')).toBeNull();
    expect(safeEventUrl(null)).toBeNull();
    expect(safeEventUrl(undefined)).toBeNull();
  });

  it('builds event paths', () => {
    expect(eventPath('oszi-furmeet')).toBe('/events/oszi-furmeet');
  });

  it('only repeats the date when an event spans several days', () => {
    const intl = createIntl({ locale: 'en', timeZone: 'UTC' });

    const sameDay = formatEventDates(intl, {
      // midday, so it is the same calendar day in any usual time zone
      starts_at: '2026-12-24T11:00:00Z',
      ends_at: '2026-12-24T13:00:00Z',
    });
    const multiDay = formatEventDates(intl, {
      starts_at: '2026-12-24T17:30:00Z',
      ends_at: '2026-12-26T11:00:00Z',
    });

    expect(sameDay.match(/2026/g)).toHaveLength(1);
    expect(multiDay.match(/2026/g)).toHaveLength(2);
    expect(
      formatEventDates(intl, {
        starts_at: '2026-12-24T17:30:00Z',
        ends_at: null,
      }),
    ).not.toContain('–');
  });
});
