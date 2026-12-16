// Furstodon: what a story looks like: its picture or background, the text
// band and the caption. Shared by the viewer and the editor's preview.
//
// All text is rendered as plain text nodes and all colours are checked.

import { useId } from 'react';

import type { ApiStoryJSON } from 'flavours/glitch/api_types/stories';

import classes from './canvas.module.scss';
import { overlayStyle, storyBackground } from './colors';

export type StoryContent = Pick<
  ApiStoryJSON,
  | 'kind'
  | 'caption'
  | 'description'
  | 'overlay_text'
  | 'overlay_text_color'
  | 'overlay_position'
  | 'background_color_from'
  | 'background_color_to'
  | 'background_angle'
>;

export const StoryCanvas: React.FC<{
  story: StoryContent;
  imageSrc?: string | null;
  onImageLoad?: () => void;
  onImageError?: () => void;
  bandRef?: React.Ref<HTMLParagraphElement>;
}> = ({ story, imageSrc, onImageLoad, onImageError, bandRef }) => {
  const captionId = useId();
  const isText = story.kind === 'text';

  return (
    <div
      className={classes.canvas}
      style={isText ? { background: storyBackground(story) } : undefined}
    >
      {!isText && imageSrc && (
        <img
          className={classes.image}
          src={imageSrc}
          alt={story.description ?? ''}
          aria-describedby={story.caption ? captionId : undefined}
          draggable={false}
          onLoad={onImageLoad}
          onError={onImageError}
        />
      )}
      {story.overlay_text && (
        <p
          ref={bandRef}
          className={classes.band}
          style={overlayStyle(story.overlay_position, story.overlay_text_color)}
        >
          {story.overlay_text}
        </p>
      )}
      {story.caption && (
        <p id={captionId} className={isText ? classes.text : classes.caption}>
          {story.caption}
        </p>
      )}
    </div>
  );
};
