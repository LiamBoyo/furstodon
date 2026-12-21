import {
  ArrowsClockwiseIcon,
  BookmarkSimpleIcon,
  ChatCircleIcon,
  HeartIcon,
  QuotesIcon,
} from '@phosphor-icons/react';

import BoostActiveIcon from '@/svg-icons/boost_active.svg?react';

import { iconWeight } from '../icon';

import {
  PawFavouriteActiveIcon,
  PawFavouriteIcon,
  pawOr,
} from './paw_favourite'; // Furstodon

export const StatusReplyIcon = ChatCircleIcon;
export const StatusReplyAllIcon = StatusReplyIcon;
export const StatusQuoteIcon = QuotesIcon;
export const StatusBoostIcon = ArrowsClockwiseIcon;
export const StatusBoostActiveIcon = BoostActiveIcon;
export const StatusLikeIcon = pawOr(PawFavouriteIcon, HeartIcon); // Furstodon
export const StatusLikeActiveIcon = pawOr(
  PawFavouriteActiveIcon,
  iconWeight(HeartIcon, 'fill'),
); // Furstodon
export const StatusBookmarkIcon = BookmarkSimpleIcon;
export const StatusBookmarkActiveIcon = iconWeight(BookmarkSimpleIcon, 'fill');
