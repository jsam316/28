export type Suit = 'S' | 'H' | 'D' | 'C';
export type Rank = '7' | '8' | '9' | '10' | 'J' | 'Q' | 'K' | 'A';

export interface Card {
  suit: Suit;
  rank: Rank;
}

export const SUITS: Suit[] = ['S', 'H', 'D', 'C'];
export const RANKS: Rank[] = ['7', '8', '9', '10', 'J', 'Q', 'K', 'A'];

// Strength order within a suit when deciding who wins a kai, weakest to strongest.
export const STRENGTH_ORDER: Rank[] = ['7', '8', 'Q', 'K', '10', 'A', '9', 'J'];

export const CARD_POINTS: Record<Rank, number> = {
  '7': 0,
  '8': 0,
  Q: 0,
  K: 0,
  '10': 1,
  A: 1,
  '9': 2,
  J: 3,
};

export const TOTAL_POINTS = 28;

// Bumped whenever the client/server messages or the rules they carry change
// incompatibly. The server reports its value on join; a client whose value
// differs warns that the server is out of date rather than playing a game
// that will not follow the rules it shows.
export const PROTOCOL_VERSION = 6;

// The oldest client protocol the server still plays with. App Store players
// update when they choose, so installed apps lag behind the server: keep this
// as low as the server can honestly support, and raise it only when an older
// app would play by the wrong rules. Anyone below it is asked to update.
export const MIN_CLIENT_PROTOCOL = 6;

export function cardId(card: Card): string {
  return `${card.rank}${card.suit}`;
}

export function cardStrength(card: Card): number {
  return STRENGTH_ORDER.indexOf(card.rank);
}

export function cardPoints(card: Card): number {
  return CARD_POINTS[card.rank];
}

export type Seat = 0 | 1 | 2 | 3;
export const SEATS: Seat[] = [0, 1, 2, 3];

export function teamOf(seat: Seat): 0 | 1 {
  return (seat % 2) as 0 | 1;
}

export function nextSeat(seat: Seat): Seat {
  return ((seat + 1) % 4) as Seat;
}

export interface Player {
  id: string;
  name: string;
  seat: Seat;
  isBot: boolean;
  connected: boolean;
}

export type Phase =
  | 'lobby'
  | 'bidding'
  | 'trump_selection'
  | 'playing'
  | 'round_end';

export interface BiddingState {
  turnSeat: Seat;
  minBid: number;
  maxBid: number;
  currentBid: number | null;
  currentBidderSeat: Seat | null;
  passed: [boolean, boolean, boolean, boolean];
  history: { seat: Seat; action: 'pass' | number }[];
}

export interface TrumpState {
  suit: Suit | null;
  card: Card | null; // the specific card set aside face-down as the trump
  chosenBySeat: Seat | null;
  revealed: boolean;
}

export interface PlayedCard {
  seat: Seat;
  card: Card;
  // Whether the trump had been exposed by the time this card hit the table.
  // A trump-suit card discarded before the exposure does not count as a trump,
  // even for a trick that ends after the exposure (when the trump suit itself
  // was led, every card that followed suit does - see countsAsTrump).
  playedAfterReveal?: boolean;
}

export interface TrickState {
  leadSeat: Seat | null;
  cards: PlayedCard[];
  trickNumber: number; // 1-8
}

export interface CompletedTrick {
  trickNumber: number;
  cards: PlayedCard[];
  winnerSeat: Seat;
  points: number;
}

export interface RoundResult {
  roundNumber: number;
  biddingTeam: 0 | 1;
  bid: number;
  pointsCaptured: [number, number];
  made: boolean;
  fullKai: boolean; // bidding team won all 8 kai (a "full kai")
  roundWinnerTeam: 0 | 1; // biddingTeam if the bid was made, the defenders otherwise
  cardsTransferred: number; // base cards handed from the losing team to the winning team
  baseCardsAfter: [number, number]; // base-card tallies once the transfer is applied
  kunukkuMarked: Seat[]; // seats freshly marked with a kunukku this round (shut out as defenders)
  kunukkuCleared: Seat[]; // seats whose kunukku was cleared this round
  kunukkuDoubled: Seat[]; // seats whose kunukku was doubled this round (failed a clearance attempt)
  // Team broken this round: it lost while already stripped of base cards, so
  // the base cards were shared out again at the starting split.
  brokenTeam: 0 | 1 | null;
}

// Kunukku ("earring") is a per-seat shame penalty: 0 = clear, 1 = marked, 2 = doubled.
export type KunukkuLevel = 0 | 1 | 2;

export interface GameState {
  players: Player[];
  dealerSeat: Seat;
  phase: Phase;
  hands: [Card[], Card[], Card[], Card[]];
  stock: [Card[], Card[], Card[], Card[]];
  firstBatchSize: number;
  secondBatchDealt: boolean;
  bidding: BiddingState;
  trump: TrumpState;
  trick: TrickState;
  completedTricks: CompletedTrick[];
  // Base cards are the match's physical score tokens: each team starts with
  // half of totalBaseCards face down and hands base cards to the winners after
  // every lost round. A team stripped of them that loses again is broken, and
  // the base cards are shared out again; play never stops on its own.
  baseCards: [number, number];
  totalBaseCards: number;
  // The seat that just called for the trump to be exposed and must therefore
  // play a trump to the current trick if it holds one.
  mustTrumpSeat: Seat | null;
  roundNumber: number;
  history: RoundResult[];
  log: string[];
  kunukku: [KunukkuLevel, KunukkuLevel, KunukkuLevel, KunukkuLevel];
}

export interface PlayerView {
  you: Seat;
  players: Player[];
  dealerSeat: Seat;
  phase: Phase;
  hand: Card[];
  handCounts: [number, number, number, number];
  secondBatchDealt: boolean;
  bidding: BiddingState;
  trump: {
    suit: Suit | null; // null if concealed and you are not the chooser
    card: Card | null; // the set-aside trump card, shown only to the chooser until revealed
    concealedForYou: boolean;
    chosenBySeat: Seat | null;
    revealed: boolean;
  };
  trick: TrickState;
  completedTricks: CompletedTrick[];
  baseCards: [number, number];
  totalBaseCards: number;
  roundNumber: number;
  history: RoundResult[];
  log: string[];
  canRequestTrumpReveal: boolean;
  canDemandRedeal: boolean;
  legalCards: Card[];
  kunukku: [KunukkuLevel, KunukkuLevel, KunukkuLevel, KunukkuLevel];
}
