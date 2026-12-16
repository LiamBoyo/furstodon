// Furstodon: what the server said about a story it did not take

import { isAxiosError } from 'axios';

interface ErrorDetails {
  details?: Record<string, { description?: string }[]>;
}

export type StoryError =
  | { type: 'fields'; fields: Record<string, string> }
  | { type: 'forbidden' }
  | { type: 'limit'; resetsAt: string | null }
  | { type: 'other' };

/** 422 answers look like { error, details: { field: [{ description }] } } */
export const parseStoryError = (error: unknown): StoryError => {
  if (!isAxiosError<ErrorDetails | undefined>(error) || !error.response) {
    return { type: 'other' };
  }

  const { status, data, headers } = error.response;

  if (status === 403) return { type: 'forbidden' };
  if (status === 429) {
    const reset: unknown = headers['x-ratelimit-reset'];
    return {
      type: 'limit',
      resetsAt: typeof reset === 'string' ? reset : null,
    };
  }
  if (status !== 422 || !data?.details) return { type: 'other' };

  const fields: Record<string, string> = {};
  for (const [name, errors] of Object.entries(data.details)) {
    // Paperclip adds image_content_type and image_file_size as well
    const field = name.startsWith('image') ? 'image' : name;
    const description = errors[0]?.description;
    if (description) fields[field] ??= description;
  }

  return Object.keys(fields).length > 0
    ? { type: 'fields', fields }
    : { type: 'other' };
};
