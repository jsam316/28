// Plays seeded games with the original engine and prints every position, in the
// same format as Sources/trace/main.swift. See check.sh.
import {
  type BotAction,
  type BotDifficulty,
  type GameState,
  type Player,
  type Seat,
  SEATS,
  cardId,
  chooseTrump,
  createGame,
  decideBotAction,
  demandRedeal,
  getCurrentActorSeat,
  getPlayerView,
  isRaisingOverPartner,
  minNextBid,
  placeBid,
  playCard,
  requestTrumpReveal,
  startNextRound,
} from '../../../../../engine/src/index.js';

// Mulberry32. Without Web Crypto the engine falls back to Math.random, so one
// seeded stream drives every shuffle and every bot.
let seed = 0;
const random = () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
Object.defineProperty(globalThis, 'crypto', { value: undefined, configurable: true });
Math.random = random;

const names = ['You', 'Anitha', 'Rajan', 'Deepa'];
const players: Player[] = SEATS.map((seat) => ({ id: `${seat}`, name: names[seat], seat, isBot: true, connected: true }));
const ids = (cards: { rank: string; suit: string }[]) => cards.map((c) => c.rank + c.suit).join(',');
const opt = (value: unknown) => (value === null || value === undefined ? '-' : String(value));
const symbols: Record<string, string> = { S: '♠', H: '♥', D: '♦', C: '♣' };
const pretty = (line: string) => line.replace(/\b(10|[7-9JQKA])([SHDC])\b/g, (_, r, s) => r + symbols[s]);

function describe(s: GameState): string {
  const b = s.bidding;
  const r = s.history.at(-1);
  return [
    s.phase,
    s.dealerSeat,
    s.roundNumber,
    s.hands.map(ids).join('/'),
    s.stock.map(ids).join('/'),
    s.secondBatchDealt,
    [b.turnSeat, opt(b.currentBid), opt(b.currentBidderSeat), b.passed.join(','), b.history.length > 0].join(' '),
    [opt(s.trump.suit), s.trump.card ? cardId(s.trump.card) : '-', opt(s.trump.chosenBySeat), s.trump.revealed].join(' '),
    `${opt(s.trick.leadSeat)} ${s.trick.trickNumber} ${s.trick.cards.map((p) => `${p.seat}${cardId(p.card)}${p.playedAfterReveal}`).join(',')}`,
    s.completedTricks.map((t) => `${t.winnerSeat}:${t.points}`).join(','),
    s.baseCards.join('-'),
    s.kunukku.join(''),
    opt(s.mustTrumpSeat),
    r
      ? [r.roundNumber, r.biddingTeam, r.bid, r.pointsCaptured, r.made, r.fullKai, r.roundWinnerTeam, r.cardsTransferred, r.baseCardsAfter, r.kunukkuMarked, r.kunukkuCleared, r.kunukkuDoubled, opt(r.brokenTeam)].join(' ')
      : '-',
    s.log.slice(-12).map(pretty).join(' / '),
  ].join('|');
}

function apply(s: GameState, seat: Seat, a: BotAction): GameState {
  if (a.type === 'bid') return placeBid(s, seat, a.value);
  if (a.type === 'redeal') return demandRedeal(s, seat);
  if (a.type === 'trump') return chooseTrump(s, seat, a.card);
  if (a.type === 'reveal') return requestTrumpReveal(s, seat);
  return playCard(s, seat, a.card);
}

// A player who picks any legal move, to reach positions the bots avoid.
function randomAction(s: GameState, seat: Seat): BotAction {
  const view = getPlayerView(s, seat);
  const pick = <T>(items: T[]) => items[Math.floor(random() * items.length)];
  if (s.phase === 'trump_selection') return { type: 'trump', card: pick(view.hand) };
  if (s.phase === 'playing') {
    if (view.canRequestTrumpReveal && random() < 0.3) return { type: 'reveal' };
    return { type: 'play', card: pick(view.legalCards) };
  }
  if (view.canDemandRedeal && random() < 0.5) return { type: 'redeal' };
  const b = s.bidding;
  const min = minNextBid(b.currentBid, b.minBid, s.secondBatchDealt, isRaisingOverPartner(b, seat));
  if (min <= b.maxBid && (b.history.length === 0 || random() < 0.25)) {
    return { type: 'bid', value: min + Math.floor(random() * Math.min(3, b.maxBid - min + 1)) };
  }
  return { type: 'bid', value: 'pass' };
}

// What the rules say to moves nobody should make: every kind, from every seat.
function refusals(s: GameState): string {
  const messages: string[] = [];
  for (const seat of SEATS) {
    const moves: BotAction[] = [
      { type: 'bid', value: 'pass' },
      { type: 'bid', value: 13 },
      { type: 'bid', value: 19 },
      { type: 'bid', value: 29 },
      { type: 'redeal' },
      { type: 'trump', card: { rank: 'J', suit: 'S' } },
      { type: 'reveal' },
      { type: 'play', card: { rank: '7', suit: 'D' } },
      ...s.hands[seat].map((card): BotAction => ({ type: 'play', card })),
    ];
    for (const move of moves) {
      const before = seed;
      try {
        apply(s, seat, move);
        messages.push('ok');
      } catch (err) {
        messages.push((err as Error).message);
      }
      seed = before;
    }
  }
  return messages.join(';');
}

const out: string[] = [];
const [games, rounds] = process.argv.slice(2).map(Number);
const kinds = ['rookie', 'regular', 'expert', 'random'] as const;
for (let game = 0; game < games; game++) {
  seed = game * 7919 + 1;
  const kind = kinds[game % 4];
  let s = createGame(players, { baseCardsPerTeam: [3, 6, 9][game % 3] });
  out.push(`game ${game} ${kind}`, describe(s));
  while (s.phase !== 'round_end' || s.roundNumber < rounds) {
    const seat = getCurrentActorSeat(s);
    if (seat === null) {
      s = startNextRound(s);
    } else {
      const view = getPlayerView(s, seat);
      out.push(`${seat} ${ids(view.legalCards)} ${view.canRequestTrumpReveal} ${view.canDemandRedeal}`);
      if (kind === 'random') out.push(refusals(s));
      s = apply(s, seat, kind === 'random' ? randomAction(s, seat) : decideBotAction(view, kind as BotDifficulty));
    }
    out.push(describe(s));
  }
}
process.stdout.write(out.join('\n') + '\n');
