const FOCUSABLE =
  'a[href], button:not([disabled]), input:not([disabled]), textarea:not([disabled]), select:not([disabled])';

/** Keeps Tab inside the element the handler is on */
export const trapFocus = (e: React.KeyboardEvent<HTMLElement>) => {
  if (e.key !== 'Tab') return;

  const items = Array.from(
    e.currentTarget.querySelectorAll<HTMLElement>(FOCUSABLE),
  );
  const first = items[0];
  const last = items.at(-1);
  const active = document.activeElement;

  if (!first || !last) {
    e.preventDefault();
  } else if (e.shiftKey && (active === first || active === e.currentTarget)) {
    e.preventDefault();
    last.focus();
  } else if (!e.shiftKey && active === last) {
    e.preventDefault();
    first.focus();
  }
};
