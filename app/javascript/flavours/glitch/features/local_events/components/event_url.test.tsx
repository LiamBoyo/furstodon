import { render, screen } from '@/testing/rendering';

import { EventUrl } from './event_url';

describe('<EventUrl />', () => {
  it('links http(s) URLs', () => {
    render(<EventUrl url='https://example.com/meet' />);

    expect(
      screen
        .getByRole('link', { name: 'https://example.com/meet' })
        .getAttribute('href'),
    ).toBe('https://example.com/meet');
  });

  it.each(['javascript:alert(1)', 'data:text/html,<script>alert(1)</script>'])(
    'shows %s as text, not as a link',
    (url) => {
      const { container } = render(<EventUrl url={url} />);

      expect(screen.queryByRole('link')).toBeNull();
      expect(screen.getByText(url).tagName).toBe('SPAN');
      expect(container.querySelector('[href]')).toBeNull();
    },
  );
});
