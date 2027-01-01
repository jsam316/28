import type { Tally } from '../utils/tally';

// The app's leaderboards and achievements. The app reports them, and
// ios/game-center/setup.mjs creates them in App Store Connect, so both read
// this list. An id is permanent once created: never change or reuse one.
const PREFIX = 'com.twentyeightgame.app.';

export interface Leaderboard {
  id: string;
  name: string;
  description: string;
  unit: [singular: string, plural: string];
  stat: keyof Tally;
}

export interface Achievement {
  id: string;
  name: string;
  before: string;
  after: string;
  points: number; // at most 100 each and 1,000 altogether
  image: string; // in ios/game-center/images
  stat: keyof Tally;
  target: number;
}

export const LEADERBOARDS: Leaderboard[] = [
  {
    id: PREFIX + 'rounds_won',
    name: 'Rounds won',
    description: 'Every round your side has won.',
    unit: [' round', ' rounds'],
    stat: 'won',
  },
  {
    id: PREFIX + 'bids_made',
    name: 'Bids made',
    description: 'Every bid you called yourself and made.',
    unit: [' bid', ' bids'],
    stat: 'bidsMade',
  },
  {
    id: PREFIX + 'best_streak',
    name: 'Longest winning streak',
    description: 'The most rounds your side has won in a row.',
    unit: [' round', ' rounds'],
    stat: 'bestStreak',
  },
];

const achievement = (
  key: string,
  name: string,
  before: string,
  after: string,
  points: number,
  stat: keyof Tally,
  target: number
): Achievement => ({ id: PREFIX + key, name, before, after, points, image: `${key}.png`, stat, target });

export const ACHIEVEMENTS: Achievement[] = [
  achievement('first_win', 'Off the mark', 'Win a round.', 'You won your first round.', 10, 'won', 1),
  achievement('wins_25', 'Regular at the table', 'Win 25 rounds.', 'You won 25 rounds.', 25, 'won', 25),
  achievement('wins_100', 'Village legend', 'Win 100 rounds.', 'You won 100 rounds.', 75, 'won', 100),
  achievement('first_bid', 'Word kept', 'Call a bid and make it.', 'You made your first bid.', 10, 'bidsMade', 1),
  achievement('bids_25', 'Safe hands', 'Make 25 of your own bids.', 'You made 25 of your own bids.', 50, 'bidsMade', 25),
  achievement('bid_20', 'Raising the stakes', 'Make a bid of 20 or more.', 'You made a bid of 20 or more.', 50, 'made20', 1),
  achievement('bid_24', 'Nerves of steel', 'Make a bid of 24 or more.', 'You made a bid of 24 or more.', 100, 'made24', 1),
  achievement('full_kai', 'Full kai', 'Bid and take all eight kai.', 'Your side bid and took all eight kai.', 75, 'fullKais', 1),
  achievement('streak_5', 'On a roll', 'Win 5 rounds in a row.', 'You won 5 rounds in a row.', 50, 'bestStreak', 5),
  achievement(
    'break',
    'Nothing left to give',
    'Break the other side: beat them when they have no base cards left.',
    'You broke the other side.',
    50,
    'breaks',
    1
  ),
  achievement('friends', 'Better together', 'Finish a round with a friend.', 'You finished a round with a friend.', 25, 'withFriends', 1),
];

// What Game Center should show for these numbers, leaving out what is still at zero.
export function reportFor(tally: Tally) {
  return {
    scores: LEADERBOARDS.map((l) => ({ id: l.id, value: tally[l.stat] })).filter((s) => s.value > 0),
    achievements: ACHIEVEMENTS.map((a) => ({
      id: a.id,
      percent: Math.min(100, Math.floor((tally[a.stat] / a.target) * 100)),
    })).filter((a) => a.percent > 0),
  };
}
