// Furstodon: "Events" section of the profile editor. The setting is local to
// this server, so it has its own endpoint instead of /api/v1/profile, whose
// update would federate an ActivityPub Update.

import { useCallback, useEffect, useState } from 'react';

import { FormattedMessage, defineMessages } from 'react-intl';

import {
  apiGetLocalEventProfileSettings,
  apiUpdateLocalEventProfileSettings,
} from 'flavours/glitch/api/local_events';
import type { ApiLocalEventProfileSettingsJSON } from 'flavours/glitch/api_types/local_events';
import { ToggleField } from 'flavours/glitch/components/form_fields';
import { AccountEditSection } from 'flavours/glitch/features/account_edit/components/section';
import { furstodonEventsEnabled } from 'flavours/glitch/initial_state';

const messages = defineMessages({
  title: {
    id: 'profile_events.settings.title',
    defaultMessage: 'Events',
  },
});

const ProfileEventsSettingsForm: React.FC = () => {
  const [settings, setSettings] =
    useState<ApiLocalEventProfileSettingsJSON | null>(null);
  const [isPending, setPending] = useState(false);

  useEffect(() => {
    const controller = new AbortController();

    apiGetLocalEventProfileSettings(controller.signal)
      .then(setSettings)
      .catch(() => {
        // Leave the section out rather than show a toggle in the wrong state
      });

    return () => {
      controller.abort();
    };
  }, []);

  const handleChange = useCallback(
    (event: React.ChangeEvent<HTMLInputElement>) => {
      const showOnProfile = event.target.checked;

      setPending(true);
      apiUpdateLocalEventProfileSettings({ show_on_profile: showOnProfile })
        .then(setSettings)
        .catch(() => {
          // Keep the previous state; the toggle stays where it was
        })
        .finally(() => {
          setPending(false);
        });
    },
    [],
  );

  if (!settings) return null;

  return (
    <AccountEditSection title={messages.title}>
      <ToggleField
        checked={settings.show_on_profile}
        onChange={handleChange}
        disabled={isPending}
        name='show_on_profile'
        label={
          <FormattedMessage
            id='profile_events.settings.show_on_profile'
            defaultMessage='Show events on my profile'
          />
        }
        hint={
          <FormattedMessage
            id='profile_events.settings.show_on_profile_hint'
            defaultMessage='Lists the upcoming public events you are interested in or going to on your profile. When turned off, you are also left out of the lists of people interested in or going to an event, but you still count towards their numbers.'
          />
        }
      />
    </AccountEditSection>
  );
};

export const ProfileEventsSettings: React.FC = () =>
  furstodonEventsEnabled ? <ProfileEventsSettingsForm /> : null;
