import assert from 'node:assert/strict';
import { test } from 'node:test';
import { cardId, getCurrentActorSeat, teamOf, type GameState } from '@twenty-eight/engine';
import {
  GUIDED_BID, createGuidedGame, lessonFor, playOthers, playerBid, playerCallsTrump, playerCard,
} from '../src/utils/guidedGame.ts';

const points = (state: GameState) =>
  state.completedTricks.filter((t) => teamOf(t.winnerSeat) === 0).reduce((sum, t) => sum + t.points, 0);

// Follows the guide, and where the choice is free takes the card at `free`.
function playThrough(free: number) {
  let state = createGuidedGame('You');
  const told: { text: string; points: number }[] = [];
  for (let i = 0; i < 100 && state.phase !== 'round_end'; i++) {
    if (getCurrentActorSeat(state) !== 0) {
      state = playOthers(state);
      continue;
    }
    const lesson = lessonFor(state)!;
    told.push({ text: lesson.text, points: points(state) });
    const { bid, card, callTrump } = lesson.guide ?? {};
    if (bid) state = playerBid(state, bid);
    else if (callTrump) state = playerCallsTrump(state);
    else {
      const hand = state.hands[0];
      const chosen = card ? hand.find((c) => cardId(c) === card) : hand[Math.min(free, hand.length - 1)];
      assert.ok(chosen, `${card} is in the hand`);
      state = playerCard(state, chosen);
    }
  }
  return { state, told };
}

test('the deal is a full deck', () => {
  const { hands, stock } = createGuidedGame('You');
  assert.equal(new Set([...hands, ...stock].flat().map(cardId)).size, 32);
});

for (const free of [0, 1]) {
  test(`the bid is made whichever card is played first at the end (${free})`, () => {
    const { state, told } = playThrough(free);
    const result = state.history[0];
    assert.equal(state.phase, 'round_end');
    assert.deepEqual([result.bid, result.made, result.fullKai], [GUIDED_BID, true, false]);
    assert.deepEqual(result.pointsCaptured, [25, 3]);
    // Three things before play, eight kai, and the call for the trump.
    assert.equal(told.length, 12);
    for (const { text, points: actual } of told) {
      const claimed = text.match(/(?:won|yours too:|have) (\d+)(?: points| so far)/);
      if (claimed) assert.equal(Number(claimed[1]), actual, text);
    }
    assert.equal(told.filter((t) => /(won|too:|have) \d+ (points|so far)/.test(t.text)).length, 5);
  });
}
