import type { ApiCommissionJSON } from '@/flavours/glitch/api_types/accounts';
import { fireEvent, render, screen } from '@/testing/rendering';

import { CommissionBadge, safeCommissionUrl } from './commission_badge';

const commission = (
  overrides: Partial<ApiCommissionJSON> = {},
): ApiCommissionJSON => ({
  status: 'open',
  note: null,
  url: null,
  ...overrides,
});

describe('CommissionBadge', () => {
  it('renders nothing without a status', () => {
    const { container } = render(<CommissionBadge commission={null} />);

    expect(container.innerHTML).toBe('');
  });

  it('renders nothing for an unknown status', () => {
    const { container } = render(
      <CommissionBadge
        commission={
          {
            status: 'hidden',
            note: null,
            url: null,
          } as unknown as ApiCommissionJSON
        }
      />,
    );

    expect(container.innerHTML).toBe('');
  });

  it('renders a plain badge without a note or link', () => {
    render(<CommissionBadge commission={commission({ status: 'closed' })} />);

    expect(screen.getByText('Commissions: closed').tagName).toBe('SPAN');
    expect(screen.queryByRole('button')).toBeNull();
  });

  it('opens the note and the link on click', () => {
    render(
      <CommissionBadge
        commission={commission({
          note: 'Sketches and refs',
          url: 'https://example.com/tos',
        })}
      />,
    );

    const button = screen.getByRole('button', { name: 'Commissions: open' });
    expect(button.getAttribute('aria-expanded')).toBe('false');
    expect(screen.queryByText('Sketches and refs')).toBeNull();

    fireEvent.click(button);

    expect(button.getAttribute('aria-expanded')).toBe('true');
    expect(screen.getByText('Sketches and refs')).toBeTruthy();

    const link = screen.getByRole('link', { name: 'https://example.com/tos' });
    expect(link.getAttribute('href')).toBe('https://example.com/tos');
    expect(link.getAttribute('target')).toBe('_blank');
    expect(link.getAttribute('rel')).toBe('noopener nofollow ugc');

    fireEvent.click(button);
    expect(button.getAttribute('aria-expanded')).toBe('false');
  });

  it('never renders a link that is not http(s)', () => {
    render(
      <CommissionBadge
        commission={commission({ note: 'Hi', url: 'javascript:alert(1)' })}
      />,
    );

    fireEvent.click(screen.getByRole('button'));

    expect(screen.getByText('Hi')).toBeTruthy();
    expect(screen.queryByRole('link')).toBeNull();
  });

  it('shows the note as plain text', () => {
    render(
      <CommissionBadge
        commission={commission({ note: '<b>bold</b> <a href="x">x</a>' })}
      />,
    );

    fireEvent.click(screen.getByRole('button'));

    expect(screen.getByText('<b>bold</b> <a href="x">x</a>')).toBeTruthy();
    expect(screen.queryByRole('link')).toBeNull();
  });
});

describe('safeCommissionUrl', () => {
  it('allows http and https only', () => {
    expect(safeCommissionUrl('https://example.com')).toBe(
      'https://example.com',
    );
    expect(safeCommissionUrl('HTTP://example.com')).toBe('HTTP://example.com');
    expect(safeCommissionUrl('javascript:alert(1)')).toBeNull();
    expect(safeCommissionUrl('data:text/html,hi')).toBeNull();
    expect(safeCommissionUrl(' https://example.com')).toBeNull();
    expect(safeCommissionUrl(null)).toBeNull();
  });
});
