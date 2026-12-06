import { createAccountFromServerJSON } from '@/flavours/glitch/models/account';
import { accountFactoryAPI } from '@/testing/factories';
import { render, screen } from '@/testing/rendering';

import { DisplayName } from './index';

const makeAccount = (badge_level?: 'unverified' | 'user' | 'organization') =>
  createAccountFromServerJSON({
    ...accountFactoryAPI({ display_name: 'Alice', acct: 'alice' }),
    badge_level,
  });

describe('DisplayName verification badge', () => {
  it('renders the badge inside the name element, after the name text', () => {
    const { container } = render(
      <DisplayName account={makeAccount('organization')} />,
    );

    const name = container.querySelector('strong.display-name__html');
    const badge = screen.getByRole('img', { name: 'Verified organization' });

    expect(name?.classList.contains('display-name__html--verified')).toBe(true);
    expect(name?.contains(badge)).toBe(true);
    expect(name?.lastElementChild).toBe(badge);
    expect(name?.firstElementChild?.textContent).toBe('Alice');
    expect(badge.getAttribute('src')).toBe('/furstodon/verified_org.png');
    expect(badge.getAttribute('alt')).toBe('Verified organization');
  });

  it('keeps the upstream markup for accounts without a badge', () => {
    const { container } = render(
      <DisplayName account={makeAccount('unverified')} />,
    );

    const name = container.querySelector('strong.display-name__html');

    expect(name?.classList.contains('display-name__html--verified')).toBe(
      false,
    );
    expect(name?.textContent).toBe('Alice');
    expect(container.querySelector('.verified-badge')).toBeNull();
  });
});
