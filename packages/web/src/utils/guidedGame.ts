import {
  type Card,
  type GameState,
  type Player,
  type Rank,
  type Seat,
  type Suit,
  chooseTrump,
  createGame,
  getCurrentActorSeat,
  placeBid,
  playCard,
  requestTrumpReveal,
} from '@twenty-eight/engine';

// The guided first game: one round with fixed cards, played on the real table
// by the real rules. The player is told what to do and why, and the other three
// follow the script below until the player's bid is safe.
// test/guidedGame.test.ts plays it through and checks every number in the text.

const card = (id: string): Card => ({ rank: id.slice(0, -1) as Rank, suit: id.slice(-1) as Suit });
const cards = (ids: string) => ids.split(' ').map(card);

// By seat: you, Anitha, Rajan (your partner), Deepa. First four cards, then four more.
const HANDS = ['JS 9S 7S JH', '7H 7C QS 7D', '10H JC QD 8S', '8H 10C JD KS'];
const STOCK = ['KD 8C AH KC', '8D 10S QH QC', 'AD 10D 9H 9C', '9D AS KH AC'];

// What the other three play, kai by kai, in the order they play. The last two
// kai are open: each plays the first card that is allowed.
const OTHERS: Partial<Record<Seat, string>>[] = [
  { 1: '7H', 2: '10H', 3: '8H' },
  { 1: '7C', 2: 'JC', 3: '10C' },
  { 2: 'QD', 3: 'JD', 1: '7D' },
  { 3: '9D', 1: '8D', 2: 'AD' },
  { 1: 'QS', 2: '8S', 3: 'KS' },
  { 1: '10S', 2: '10D', 3: 'AS' },
];

export const GUIDED_BID = 16;

// The one thing the player may do now. Without it the choice is theirs.
export interface Guide {
  bid?: 'pass' | number;
  card?: string;
  callTrump?: true;
  // Something is being explained: show the cards and nothing else.
  reading?: true;
}

export interface Lesson {
  text: string;
  guide?: Guide;
}

// Read before the first bid, one at a time.
export const INTRO = [
  'You sit at the bottom. Rajan, across the table, is your partner. Anitha and Deepa play against you two.',
  'The dots on a card are its points: Jack 3, nine 2, ace and ten 1. All the cards together make 28. The same cards are the strongest. From high to low: J, 9, A, 10, K, Q, 8, 7.',
];

const PLAYS: Lesson[] = [
  {
    text: 'Now eight turns, each called a kai. Everyone plays one card, and the strongest card of the first suit wins them all. Play your J♥: no other heart beats it.',
    guide: { card: 'JH' },
  },
  {
    text: "You won 4 points, and the winner starts the next kai. You can't start with spades while the trump is secret. Play the low 8♣ and let Rajan try to win.",
    guide: { card: '8C' },
  },
  {
    text: "Rajan won, and your partner's points are yours too: 8 so far. Now diamonds were played first. You must play the same suit if you have it, so give up your K♦.",
    guide: { card: 'KD' },
  },
  {
    text: 'Deepa started with the 9♦, and you have no diamonds left. So you may call for the trump. Everyone sees it, and from then on spades beat every other suit.',
    guide: { callTrump: true },
  },
  {
    text: 'Your 7 beat a 9, because it is a trump. You have 11 points. Now that everyone knows the trump, you can start with it. Play the J♠.',
    guide: { card: 'JS' },
  },
  {
    text: 'You have 14 points and need 16. With the Jack gone, nothing beats your 9♠. Play it.',
    guide: { card: '9S' },
  },
  { text: 'You have 19 points, so your bid is made. Play the last two cards in any order you like.' },
  { text: 'One card left. Play it to finish the round.' },
];

// What to tell the player now, or null while the others act.
export function lessonFor(state: GameState): Lesson | null {
  if (getCurrentActorSeat(state) !== 0) return null;
  if (state.phase === 'bidding') {
    return state.secondBatchDealt
      ? {
          text: 'Nobody bid higher, and you got four more cards. You could raise to 24 or more now, but that is too much for these cards. Hold your bid.',
          guide: { bid: 'pass' },
        }
      : {
          text: `These are your first four cards. A bid is a promise of how many points your side will win. Two Jacks and a nine are strong, so bid ${GUIDED_BID}.`,
          guide: { bid: GUIDED_BID },
        };
  }
  if (state.phase === 'trump_selection') {
    return {
      text: 'Choose a secret trump suit by putting one card aside. You have three spades, so choose spades. Use the 7♠ and keep the strong ones.',
      guide: { card: '7S' },
    };
  }
  if (state.mustTrumpSeat === 0) {
    return { text: 'After calling, you must play a trump. Your smallest, the 7♠, is enough to win here.', guide: { card: '7S' } };
  }
  return PLAYS[state.completedTricks.length];
}

export function waitingText(state: GameState): string {
  if (state.phase === 'bidding') return 'The others decide whether to bid higher…';
  return 'Watch what the others play…';
}

export function createGuidedGame(name: string): GameState {
  const players = [name, 'Anitha', 'Rajan', 'Deepa'].map(
    (n, seat): Player => ({ id: seat === 0 ? 'you' : `bot-${seat}`, name: n, seat: seat as Seat, isBot: seat !== 0, connected: true })
  );
  const game = createGame(players);
  return {
    ...game,
    dealerSeat: 3, // so that the player bids first and starts the first kai
    hands: HANDS.map(cards) as GameState['hands'],
    stock: STOCK.map(cards) as GameState['stock'],
    bidding: { ...game.bidding, turnSeat: 0 },
    log: [`Round 1: cards dealt. ${name} opens the bidding.`],
  };
}

// The next move of whichever of the other three is to act.
export function playOthers(state: GameState): GameState {
  const seat = getCurrentActorSeat(state);
  if (seat === null || seat === 0) return state;
  if (state.phase === 'bidding') return placeBid(state, seat, 'pass');
  const scripted = OTHERS[state.completedTricks.length]?.[seat];
  if (scripted) return playCard(state, seat, card(scripted));
  const led = state.trick.cards[0]?.card.suit;
  const hand = state.hands[seat];
  return playCard(state, seat, hand.find((c) => c.suit === led) ?? hand[0]);
}

export function playerBid(state: GameState, value: 'pass' | number): GameState {
  return placeBid(state, 0, value);
}

export function playerCard(state: GameState, chosen: Card): GameState {
  return state.phase === 'trump_selection' ? chooseTrump(state, 0, chosen) : playCard(state, 0, chosen);
}

export function playerCallsTrump(state: GameState): GameState {
  return requestTrumpReveal(state, 0);
}
