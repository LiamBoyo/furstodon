import { useLocation } from 'react-router';
import { Link } from 'react-router-dom';

import type { ApiNameTagJSON } from '@/flavours/glitch/api_types/accounts';
import { createAccountFromServerJSON } from '@/flavours/glitch/models/account';
import { accountFactoryAPI } from '@/testing/factories';
import { fireEvent, render, screen } from '@/testing/rendering';

import { DisplayName } from './display_name';
import { Hotkeys } from './hotkeys';
import { NameTag } from './name_tag';

const makeAccount = (name_tag: ApiNameTagJSON | null) =>
  createAccountFromServerJSON({
    ...accountFactoryAPI({ id: '1', display_name: 'Alice', acct: 'alice' }),
    name_tag,
  });

const CurrentPath: React.FC = () => {
  const location = useLocation();

  return <span data-testid='path'>{location.pathname}</span>;
};

/**
 * A post the way timelines render one: the whole post opens on click and on
 * Enter (a native keyboard shortcut), and the author's name is a link to the
 * profile.
 */
const renderPost = (name_tag: ApiNameTagJSON | null) => {
  const openPost = vi.fn();
  const openProfile = vi.fn();

  render(
    <>
      <Hotkeys handlers={{ open: openPost }} onClick={openPost}>
        <Link to='/@alice' onClick={openProfile}>
          <DisplayName account={makeAccount(name_tag)} variant='noDomain' />
        </Link>
      </Hotkeys>
      <CurrentPath />
    </>,
  );

  return { openPost, openProfile };
};

describe('NameTag', () => {
  it('renders a tag without an event as plain text', () => {
    const { container } = render(
      <NameTag tag={{ text: 'Ask me', event_slug: null }} />,
    );

    expect(container.textContent).toBe('🔜 Ask me');
    expect(screen.queryByRole('link')).toBeNull();
  });

  it('renders nothing without a tag', () => {
    const { container } = render(<NameTag tag={null} />);

    expect(container.innerHTML).toBe('');
  });

  it('is a real link where it is not inside another link', () => {
    render(<NameTag tag={{ text: 'MFF', event_slug: 'mff' }} asLink />);

    const link = screen.getByRole('link', { name: '🔜 MFF' });

    expect(link.tagName).toBe('A');
    expect(link.getAttribute('href')).toBe('/events/mff');
  });
});

describe('NameTag inside a post', () => {
  it('shows the tag inside the name element, after the name', () => {
    renderPost({ text: 'MFF', event_slug: 'mff' });

    const tag = screen.getByRole('link', { name: '🔜 MFF' });
    const name = tag.closest('strong.display-name__html');

    expect(tag.tagName).toBe('SPAN');
    expect(name?.firstElementChild?.textContent).toBe('Alice');
    expect(name?.lastElementChild).toBe(tag);
    // No nested links: the tag is not an <a> inside the profile link
    expect(tag.closest('a')?.querySelector('a')).toBeNull();
  });

  it('opens the event on click without opening the post or the profile', () => {
    const { openPost, openProfile } = renderPost({
      text: 'MFF',
      event_slug: 'mff',
    });

    fireEvent.click(screen.getByRole('link', { name: '🔜 MFF' }));

    expect(screen.getByTestId('path').textContent).toBe('/events/mff');
    expect(openPost).not.toHaveBeenCalled();
    expect(openProfile).not.toHaveBeenCalled();
  });

  it('opens the event on Enter without opening the post', () => {
    const { openPost, openProfile } = renderPost({
      text: 'MFF',
      event_slug: 'mff',
    });

    const tag = screen.getByRole('link', { name: '🔜 MFF' });
    expect(tag.tabIndex).toBe(0);

    fireEvent.keyDown(tag, { key: 'Enter' });

    expect(screen.getByTestId('path').textContent).toBe('/events/mff');
    expect(openPost).not.toHaveBeenCalled();
    expect(openProfile).not.toHaveBeenCalled();
  });

  it('still lets the rest of the post open it', () => {
    const { openPost } = renderPost({ text: 'MFF', event_slug: 'mff' });

    fireEvent.keyDown(screen.getByText('Alice'), { key: 'Enter' });

    expect(openPost).toHaveBeenCalled();
  });

  it('keeps a tag without an event as text that does not catch clicks', () => {
    const { openProfile } = renderPost({ text: 'Bday', event_slug: null });

    const tag = screen.getByText('🔜 Bday');
    expect(tag.getAttribute('role')).toBeNull();

    fireEvent.click(tag);

    expect(openProfile).toHaveBeenCalled();
    expect(screen.getByTestId('path').textContent).toBe('/@alice');
  });
});
