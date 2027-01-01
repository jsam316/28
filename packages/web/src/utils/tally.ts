import { teamOf, type PlayerView } from '@twenty-eight/engine';

// What is counted for a player. The game never ends by itself, so everything
// is counted in rounds.
export interface Tally {
  rounds: number;
  won: number;
  streak: number; // rounds won in a row, up to now
  bestStreak: number;
  bids: number; // rounds this player declared, not their partner
  bidsMade: number;
  highestBid: number; // the highest one they made
  made20: number; // bids of 20 or more that they made
  made24: number;
  fullKais: number; // their side bid and took all eight kai
  breaks: number; // their side broke the other
  withFriends: number; // rounds with another person at the table
}

export type GameMode = 'solo' | 'online';
export type Stats = Record<'all' | GameMode, Tally>;

const EMPTY: Tally = {
  rounds: 0,
  won: 0,
  streak: 0,
  bestStreak: 0,
  bids: 0,
  bidsMade: 0,
  highestBid: 0,
  made20: 0,
  made24: 0,
  fullKais: 0,
  breaks: 0,
  withFriends: 0,
};

// Whatever was stored may be from another version, or edited by hand.
function readTally(stored: unknown): Tally {
  const from = (stored && typeof stored === 'object' ? stored : {}) as Record<string, unknown>;
  const tally = { ...EMPTY };
  for (const key of Object.keys(EMPTY) as (keyof Tally)[]) {
    const value = from[key];
    if (Number.isSafeInteger(value) && (value as number) >= 0) tally[key] = value as number;
  }
  return tally;
}

export function readStats(stored: unknown): Stats {
  const from = (stored && typeof stored === 'object' ? stored : {}) as Record<string, unknown>;
  return { all: readTally(from.all), solo: readTally(from.solo), online: readTally(from.online) };
}

// True when a round was settled between these two views. Opening a game that
// already shows a result has no earlier view, so that round is not counted again.
export function roundJustEnded(last: PlayerView | null, view: PlayerView): boolean {
  return last !== null && view.phase === 'round_end' && (last.phase !== 'round_end' || last.roundNumber !== view.roundNumber);
}

function addTo(tally: Tally, view: PlayerView): Tally {
  const result = view.history[view.history.length - 1];
  const mySide = teamOf(view.you);
  const won = result.roundWinnerTeam === mySide;
  const iMadeIt = view.bidding.currentBidderSeat === view.you && result.made;
  const streak = won ? tally.streak + 1 : 0;
  const count = (happened: boolean) => (happened ? 1 : 0);
  return {
    rounds: tally.rounds + 1,
    won: tally.won + count(won),
    streak,
    bestStreak: Math.max(tally.bestStreak, streak),
    bids: tally.bids + count(view.bidding.currentBidderSeat === view.you),
    bidsMade: tally.bidsMade + count(iMadeIt),
    highestBid: iMadeIt ? Math.max(tally.highestBid, result.bid) : tally.highestBid,
    made20: tally.made20 + count(iMadeIt && result.bid >= 20),
    made24: tally.made24 + count(iMadeIt && result.bid >= 24),
    fullKais: tally.fullKais + count(won && result.fullKai),
    breaks: tally.breaks + count(won && (result.brokenTeam ?? null) !== null),
    withFriends: tally.withFriends + count(view.players.some((p) => p.seat !== view.you && !p.isBot)),
  };
}

// view must show a settled round.
export function addRound(stats: Stats, view: PlayerView, mode: GameMode): Stats {
  return { ...stats, all: addTo(stats.all, view), [mode]: addTo(stats[mode], view) };
}
