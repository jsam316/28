// Mirrors packages/engine/src/types.ts.

public enum Suit: String, Codable, CaseIterable, Sendable {
    case spades = "S", hearts = "H", diamonds = "D", clubs = "C"

    public var symbol: String {
        switch self {
        case .spades: "♠"
        case .hearts: "♥"
        case .diamonds: "♦"
        case .clubs: "♣"
        }
    }

    public var name: String {
        switch self {
        case .spades: "Spades"
        case .hearts: "Hearts"
        case .diamonds: "Diamonds"
        case .clubs: "Clubs"
        }
    }

    public var isRed: Bool { self == .hearts || self == .diamonds }
}

public enum Rank: String, Codable, CaseIterable, Sendable {
    case seven = "7", eight = "8", nine = "9", ten = "10"
    case jack = "J", queen = "Q", king = "K", ace = "A"

    /// Strength within a suit when deciding who wins a kai, weakest first.
    public var strength: Int {
        switch self {
        case .seven: 0
        case .eight: 1
        case .queen: 2
        case .king: 3
        case .ten: 4
        case .ace: 5
        case .nine: 6
        case .jack: 7
        }
    }

    public var points: Int {
        switch self {
        case .jack: 3
        case .nine: 2
        case .ace, .ten: 1
        default: 0
        }
    }

    public var name: String {
        switch self {
        case .jack: "Jack"
        case .queen: "Queen"
        case .king: "King"
        case .ace: "Ace"
        default: rawValue
        }
    }
}

public struct Card: Hashable, Codable, Sendable {
    public let suit: Suit
    public let rank: Rank

    public init(_ rank: Rank, _ suit: Suit) {
        self.rank = rank
        self.suit = suit
    }

    public var strength: Int { rank.strength }
    public var points: Int { rank.points }
    public var label: String { rank.rawValue + suit.symbol }
}

public let totalPoints = 28

/// 0...3, in playing order. Seats 0 and 2 are team 0, seats 1 and 3 team 1.
public typealias Seat = Int
public typealias Team = Int

public let allSeats: [Seat] = [0, 1, 2, 3]
public func teamOf(_ seat: Seat) -> Team { seat % 2 }
public func nextSeat(_ seat: Seat) -> Seat { (seat + 1) % 4 }
public func partnerOf(_ seat: Seat) -> Seat { (seat + 2) % 4 }

/// A source of numbers in 0..<1, passed in so that a game can be repeated.
public typealias RandomSource = () -> Double
public let secureRandom: RandomSource = { Double.random(in: 0..<1) }

/// A repeatable source (Mulberry32) for tests, the same as in parity/trace.ts.
public func seededRandom(_ seed: UInt32) -> RandomSource {
    var seed = seed
    return {
        seed = seed &+ 0x6d2b_79f5
        var t = (seed ^ (seed >> 15)) &* (1 | seed)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }
}

public struct RuleError: Error, Equatable {
    public let message: String
    init(_ message: String) { self.message = message }
}

public enum Phase: String, Codable, Sendable {
    case bidding
    case trumpSelection = "trump_selection"
    case playing
    case roundEnd = "round_end"
}

public enum BidAction: Equatable, Sendable {
    case pass
    case bid(Int)
}

public struct BiddingState: Codable, Equatable, Sendable {
    public internal(set) var turnSeat: Seat
    public internal(set) var minBid: Int
    public internal(set) var maxBid: Int
    public internal(set) var currentBid: Int?
    public internal(set) var currentBidderSeat: Seat?
    public internal(set) var passed = [false, false, false, false]
    /// Whether anyone has bid or passed since the deal.
    public internal(set) var started = false
}

public struct TrumpState: Codable, Equatable, Sendable {
    public internal(set) var suit: Suit?
    /// The card set aside face down as the trump.
    public internal(set) var card: Card?
    public internal(set) var chosenBySeat: Seat?
    public internal(set) var revealed = false
}

public struct PlayedCard: Codable, Equatable, Sendable {
    public let seat: Seat
    public let card: Card
    /// A trump-suit card discarded before the trump was exposed is no trump.
    public let playedAfterReveal: Bool

    public init(seat: Seat, card: Card, playedAfterReveal: Bool) {
        self.seat = seat
        self.card = card
        self.playedAfterReveal = playedAfterReveal
    }
}

public struct TrickState: Codable, Equatable, Sendable {
    public internal(set) var leadSeat: Seat?
    public internal(set) var cards: [PlayedCard] = []
    public internal(set) var trickNumber = 1
}

public struct CompletedTrick: Codable, Equatable, Sendable {
    public let trickNumber: Int
    public let cards: [PlayedCard]
    public let winnerSeat: Seat
    public let points: Int
}

public struct RoundResult: Codable, Equatable, Sendable {
    public let roundNumber: Int
    public let biddingTeam: Team
    public let bid: Int
    public let pointsCaptured: [Int]
    public let made: Bool
    public let fullKai: Bool
    public let roundWinnerTeam: Team
    public let cardsTransferred: Int
    public let baseCardsAfter: [Int]
    public let kunukkuMarked: [Seat]
    public let kunukkuCleared: [Seat]
    public let kunukkuDoubled: [Seat]
    /// The team that lost with no base cards left, so they were shared again.
    public let brokenTeam: Team?
}

public struct GameState: Codable, Equatable, Sendable {
    public internal(set) var names: [String]
    public internal(set) var dealerSeat: Seat
    public internal(set) var phase: Phase
    public internal(set) var hands: [[Card]]
    public internal(set) var stock: [[Card]]
    public internal(set) var secondBatchDealt = false
    public internal(set) var bidding: BiddingState
    public internal(set) var trump = TrumpState()
    public internal(set) var trick: TrickState
    public internal(set) var completedTricks: [CompletedTrick] = []
    public internal(set) var baseCards: [Int]
    public internal(set) var totalBaseCards: Int
    /// The seat that just called for the trump and must play one if it can.
    public internal(set) var mustTrumpSeat: Seat?
    public internal(set) var roundNumber: Int
    public internal(set) var lastResult: RoundResult?
    /// The latest events only; the original keeps them all.
    public internal(set) var log: [String]
    /// Ear clips per seat, 0 to 2.
    public internal(set) var kunukku: [Int]

    static let logLimit = 12

    mutating func note(_ line: String) {
        log.append(line)
        if log.count > Self.logLimit { log.removeFirst(log.count - Self.logLimit) }
    }
}

/// Everything one seat is allowed to know. Bots decide from this alone.
public struct PlayerView: Sendable {
    public var you: Seat
    public var phase: Phase
    public var hand: [Card]
    public var handCounts: [Int]
    public var secondBatchDealt: Bool
    public var bidding: BiddingState
    /// `suit` and `card` are nil while concealed from this seat.
    public var trump: TrumpState
    public var trick: TrickState
    public var completedTricks: [CompletedTrick]
    public var canRequestTrumpReveal: Bool
    public var canDemandRedeal: Bool
    public var legalCards: [Card]
    public var kunukku: [Int]
}
