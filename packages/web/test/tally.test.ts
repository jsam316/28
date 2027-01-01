import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { test } from 'node:test';
import type { PlayerView, RoundResult } from '@twenty-eight/engine';
import { ACHIEVEMENTS, LEADERBOARDS, reportFor } from '../src/native/gameCenterItems.ts';
import { addRound, readStats, roundJustEnded } from '../src/utils/tally.ts';

// A settled round as seat 0 sees it. Seats 0 and 2 are one side.
function round(result: Partial<RoundResult>, bidder = 0, friend = false): PlayerView {
  return {
    you: 0,
    phase: 'round_end',
    roundNumber: 1,
    players: [0, 1, 2, 3].map((seat) => ({ seat, isBot: seat !== 0 && !(friend && seat === 2) })),
    bidding: { currentBidderSeat: bidder },
    history: [{ bid: 16, made: true, fullKai: false, roundWinnerTeam: 0, brokenTeam: null, ...result }],
  } as unknown as PlayerView;
}

test('counts wins, streaks and only your own bids', () => {
  let stats = readStats(null);
  stats = addRound(stats, round({ bid: 21 }), 'solo');
  stats = addRound(stats, round({ bid: 25, fullKai: true }, 2, true), 'online');
  stats = addRound(stats, round({ made: false, roundWinnerTeam: 1, bid: 24 }), 'solo');
  stats = addRound(stats, round({ made: false, roundWinnerTeam: 0, brokenTeam: 1 }, 1), 'solo');
  assert.deepEqual(stats.all, {
    rounds: 4, won: 3, streak: 1, bestStreak: 2, bids: 2, bidsMade: 1, highestBid: 21,
    made20: 1, made24: 0, fullKais: 1, breaks: 1, withFriends: 1,
  });
  assert.equal(stats.solo.rounds, 3);
  assert.equal(stats.online.rounds, 1);
});

test("the other side's full kai and break are not yours", () => {
  const { all } = addRound(readStats(null), round({ roundWinnerTeam: 1, fullKai: true, brokenTeam: 0 }, 1), 'solo');
  assert.deepEqual([all.won, all.fullKais, all.breaks], [0, 0, 0]);
});

test('a round is counted once', () => {
  const end = round({});
  assert.equal(roundJustEnded(null, end), false); // a saved game opened on its result
  assert.equal(roundJustEnded({ ...end, phase: 'playing' }, end), true);
  assert.equal(roundJustEnded(end, { ...end }), false);
});

test('unreadable saves start again from zero', () => {
  for (const bad of ['x', 7, [], { all: { rounds: -1, won: 'many', bids: 2.5 } }]) {
    assert.equal(readStats(bad).all.rounds, 0);
  }
  assert.equal(readStats({ all: { rounds: 3 } }).all.rounds, 3);
});

test('Game Center gets totals and progress, and nothing that is still zero', () => {
  const stats = addRound(readStats(null), round({}), 'solo');
  const { scores, achievements } = reportFor(stats.all);
  assert.deepEqual(scores.map((s) => s.value), [1, 1, 1]);
  const percent = Object.fromEntries(achievements.map((a) => [a.id.split('.').pop(), a.percent]));
  assert.deepEqual(percent, { first_win: 100, wins_25: 4, wins_100: 1, first_bid: 100, bids_25: 4, streak_5: 20 });
});

test("the items fit Apple's limits", () => {
  const ids = [...LEADERBOARDS, ...ACHIEVEMENTS].map((i) => i.id);
  assert.equal(new Set(ids).size, ids.length);
  assert.ok(ACHIEVEMENTS.every((a) => a.points <= 100));
  assert.ok(ACHIEVEMENTS.reduce((sum, a) => sum + a.points, 0) <= 1000);
  for (const a of ACHIEVEMENTS) {
    assert.ok(existsSync(new URL(`../ios/game-center/images/${a.image}`, import.meta.url)), a.image);
  }
});
