// Furstodon: "X, Y and 3 other accounts you follow are going" on event cards,
// in the events list and on the event page. Built from followed_attending
// (two sample accounts, going first, and the going/interested counts).

import { FormattedMessage } from 'react-intl';

import { Link } from 'react-router-dom';

import type {
  ApiLocalEventFollowedAttendingJSON,
  LocalEventParticipationStatus,
} from 'flavours/glitch/api_types/local_events';

type Kind = LocalEventParticipationStatus | 'mixed';

const kindOf = ({
  going_count,
  interested_count,
}: ApiLocalEventFollowedAttendingJSON): Kind => {
  if (going_count > 0 && interested_count > 0) return 'mixed';
  return going_count > 0 ? 'going' : 'interested';
};

const OneName: React.FC<{ a: React.ReactNode; status: Kind }> = ({
  a,
  status,
}) =>
  status === 'going' ? (
    <FormattedMessage
      id='followed_attending.one_going'
      defaultMessage='{a} is going'
      values={{ a }}
    />
  ) : (
    <FormattedMessage
      id='followed_attending.one_interested'
      defaultMessage='{a} is interested'
      values={{ a }}
    />
  );

const TwoNames: React.FC<{
  a: React.ReactNode;
  b: React.ReactNode;
  kind: Kind;
}> = ({ a, b, kind }) => {
  switch (kind) {
    case 'going':
      return (
        <FormattedMessage
          id='followed_attending.two_going'
          defaultMessage='{a} and {b} are going'
          values={{ a, b }}
        />
      );
    case 'interested':
      return (
        <FormattedMessage
          id='followed_attending.two_interested'
          defaultMessage='{a} and {b} are interested'
          values={{ a, b }}
        />
      );
    default:
      return (
        <FormattedMessage
          id='followed_attending.two_mixed'
          defaultMessage='{a} is going, {b} is interested'
          values={{ a, b }}
        />
      );
  }
};

const MoreNames: React.FC<{
  a: React.ReactNode;
  b: React.ReactNode;
  others: number;
  kind: Kind;
  onShowAll?: () => void;
  expanded?: boolean;
}> = ({ a, b, others, kind, onShowAll, expanded }) => {
  const more = (chunks: React.ReactNode) =>
    onShowAll ? (
      <button
        type='button'
        className='link-button followed-attending__more'
        aria-expanded={expanded}
        onClick={onShowAll}
      >
        {chunks}
      </button>
    ) : (
      chunks
    );
  const values = { a, b, others, more };

  switch (kind) {
    case 'going':
      return (
        <FormattedMessage
          id='followed_attending.more_going'
          defaultMessage='{a}, {b} and <more>{others, plural, one {# other account you follow} other {# other accounts you follow}}</more> are going'
          values={values}
        />
      );
    case 'interested':
      return (
        <FormattedMessage
          id='followed_attending.more_interested'
          defaultMessage='{a}, {b} and <more>{others, plural, one {# other account you follow} other {# other accounts you follow}}</more> are interested'
          values={values}
        />
      );
    default:
      return (
        <FormattedMessage
          id='followed_attending.more_mixed'
          defaultMessage='{a}, {b} and <more>{others, plural, one {# other account you follow} other {# other accounts you follow}}</more> are going or interested'
          values={values}
        />
      );
  }
};

/** Only the number, for small cards that are links themselves */
export const FollowedAttendingCount: React.FC<{
  summary: ApiLocalEventFollowedAttendingJSON | null | undefined;
}> = ({ summary }) => {
  if (!summary) return null;

  const count = summary.going_count + summary.interested_count;
  if (count === 0) return null;

  return (
    <span className='followed-attending followed-attending--compact'>
      <FormattedMessage
        id='followed_attending.compact'
        defaultMessage='{count, plural, one {# account you follow} other {# accounts you follow}}'
        values={{ count }}
      />
    </span>
  );
};

export const FollowedAttending: React.FC<{
  summary: ApiLocalEventFollowedAttendingJSON | null | undefined;
  /** Makes "N other accounts you follow" a button that opens the full list */
  onShowAll?: () => void;
  /** Whether that list is open (aria-expanded) */
  showAllExpanded?: boolean;
  /** Plain names instead of profile links, e.g. inside a card that is a link */
  linkNames?: boolean;
}> = ({ summary, onShowAll, showAllExpanded, linkNames = true }) => {
  if (!summary) return null;

  const total = summary.going_count + summary.interested_count;
  const samples = summary.accounts;
  if (total === 0) return null;
  if (samples.length === 0) return <FollowedAttendingCount summary={summary} />;

  const names = samples.map(({ account }) =>
    linkNames ? (
      <Link
        key={account.id}
        to={`/@${account.acct}`}
        className='followed-attending__name'
      >
        <bdi>{account.display_name || account.username}</bdi>
      </Link>
    ) : (
      <bdi key={account.id} className='followed-attending__name'>
        {account.display_name || account.username}
      </bdi>
    ),
  );

  const kind = kindOf(summary);
  const others = total - samples.length;

  let text: React.ReactNode;

  if (samples.length === 1 || !samples[1]) {
    text = <OneName a={names[0]} status={samples[0]?.status ?? kind} />;
  } else if (others <= 0) {
    text = <TwoNames a={names[0]} b={names[1]} kind={kind} />;
  } else {
    text = (
      <MoreNames
        a={names[0]}
        b={names[1]}
        others={others}
        kind={kind}
        onShowAll={onShowAll}
        expanded={showAllExpanded}
      />
    );
  }

  return <span className='followed-attending'>{text}</span>;
};
