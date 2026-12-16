// Furstodon: made-up stories for the tests

import { accountFactoryAPI } from '@/testing/factories';
import type {
  ApiStoryJSON,
  ApiStoryTrayGroupJSON,
  ApiStoryTrayJSON,
} from 'flavours/glitch/api_types/stories';

export const makeGroup = (
  name: string,
  stories: Record<string, boolean>,
  overrides: Partial<ApiStoryTrayGroupJSON> = {},
): ApiStoryTrayGroupJSON => ({
  account: accountFactoryAPI({ id: name, acct: name, display_name: name }),
  unseen_count: Object.values(stories).filter((seen) => !seen).length,
  tagged: false,
  // Keys with a letter keep their order, unlike plain numbers
  stories: Object.entries(stories).map(([id, seen]) => ({
    id,
    seen,
    created_at: '2026-12-16T10:00:00.000Z',
  })),
  ...overrides,
});

export const makeTray = ({
  own,
  ...overrides
}: Partial<Omit<ApiStoryTrayJSON, 'own'>> & {
  own?: Partial<ApiStoryTrayJSON['own']>;
} = {}): ApiStoryTrayJSON => ({
  following: [],
  discover: [],
  ...overrides,
  own: {
    stories: [],
    can_post: true,
    can_post_public: true,
    remaining: 10,
    resets_at: '2026-12-17T00:00:00.000Z',
    ...own,
  },
});

export const makeStory = (
  id: string,
  overrides: Partial<ApiStoryJSON> = {},
): ApiStoryJSON => ({
  id,
  kind: 'text',
  caption: `Caption ${id}`,
  description: null,
  overlay_text: null,
  overlay_text_color: null,
  overlay_position: null,
  background_color_from: '#112233',
  background_color_to: null,
  background_angle: null,
  created_at: '2026-12-16T10:00:00.000Z',
  expires_at: '2026-12-17T10:00:00.000Z',
  own: false,
  seen: false,
  tagged: false,
  tags: [],
  account: accountFactoryAPI({ id: 'ann', acct: 'ann', display_name: 'ann' }),
  ...overrides,
});
