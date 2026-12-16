// Furstodon: closing the viewer puts the focus back on the avatar that
// opened it. The tray is usually mounted again at that point.

let pendingKey: string | null = null;

const focusPending = () => {
  if (!pendingKey) return;

  const element = document.querySelector<HTMLElement>(
    `[data-story-author="${CSS.escape(pendingKey)}"]`,
  );
  if (element) {
    pendingKey = null;
    element.focus();
  }
};

let openedKey: string | null = null;

export const rememberOpenedStory = (key: string) => {
  openedKey = key;
};

/** When the viewer closes */
export const returnFocusToTray = () => {
  // Strict mode runs this twice, the second time with nothing remembered
  pendingKey = openedKey ?? pendingKey;
  openedKey = null;
  // Once the route has changed; the tray also asks when it mounts
  setTimeout(focusPending, 0);
};

/** When the tray mounts: after the page's heading has had the focus */
export const takeReturnedFocus = () => {
  setTimeout(focusPending, 0);
};
