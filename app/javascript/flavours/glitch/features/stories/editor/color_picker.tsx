// Furstodon: ready-made colours and an own one

import { useCallback } from 'react';

import { defineMessages, useIntl } from 'react-intl';

import { BACKGROUNDS, storyBackground, TEXT_COLORS } from '../colors';

import classes from './styles.module.scss';

const messages = defineMessages({
  color: { id: 'furstodon.stories.color', defaultMessage: 'Colour {color}' },
  custom: {
    id: 'furstodon.stories.color.custom',
    defaultMessage: 'Own colour',
  },
  first: {
    id: 'furstodon.stories.color.first',
    defaultMessage: 'First colour',
  },
  second: {
    id: 'furstodon.stories.color.second',
    defaultMessage: 'Second colour',
  },
});

export const TextColorPicker: React.FC<{
  label: string;
  value: string;
  onChange: (color: string) => void;
}> = ({ label, value, onChange }) => {
  const intl = useIntl();

  const handleClick = useCallback(
    (e: React.MouseEvent<HTMLButtonElement>) => {
      onChange(e.currentTarget.value);
    },
    [onChange],
  );
  const handleCustom = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      onChange(e.target.value);
    },
    [onChange],
  );

  return (
    <div className={classes.swatches} role='group' aria-label={label}>
      {TEXT_COLORS.map((color) => (
        <button
          key={color}
          type='button'
          value={color}
          className={classes.swatch}
          style={{ background: color }}
          aria-label={intl.formatMessage(messages.color, { color })}
          aria-pressed={value === color}
          onClick={handleClick}
        />
      ))}
      <input
        type='color'
        className={classes.swatch}
        value={value}
        aria-label={intl.formatMessage(messages.custom)}
        onChange={handleCustom}
      />
    </div>
  );
};

export const BackgroundPicker: React.FC<{
  label: string;
  from: string;
  /** null for a single colour */
  to: string | null;
  onChange: (from: string, to: string | null) => void;
}> = ({ label, from, to, onChange }) => {
  const intl = useIntl();

  const handleClick = useCallback(
    (e: React.MouseEvent<HTMLButtonElement>) => {
      const preset = BACKGROUNDS[Number(e.currentTarget.value)];
      if (preset) onChange(preset.from, to === null ? null : preset.to);
    },
    [onChange, to],
  );
  const handleFrom = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      onChange(e.target.value, to);
    },
    [onChange, to],
  );
  const handleTo = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      onChange(from, e.target.value);
    },
    [onChange, from],
  );

  return (
    <div className={classes.swatches} role='group' aria-label={label}>
      {BACKGROUNDS.map((preset, index) => {
        const presetTo = to === null ? null : preset.to;
        return (
          <button
            key={preset.from}
            type='button'
            value={index}
            className={classes.swatch}
            style={{
              background: storyBackground({
                background_color_from: preset.from,
                background_color_to: presetTo,
                background_angle: 135,
              }),
            }}
            aria-label={intl.formatMessage(messages.color, {
              color: presetTo ? `${preset.from} – ${presetTo}` : preset.from,
            })}
            aria-pressed={from === preset.from && to === presetTo}
            onClick={handleClick}
          />
        );
      })}
      <input
        type='color'
        className={classes.swatch}
        value={from}
        aria-label={intl.formatMessage(messages.first)}
        onChange={handleFrom}
      />
      {to !== null && (
        <input
          type='color'
          className={classes.swatch}
          value={to}
          aria-label={intl.formatMessage(messages.second)}
          onChange={handleTo}
        />
      )}
    </div>
  );
};
