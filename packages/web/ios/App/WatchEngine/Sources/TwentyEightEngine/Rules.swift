// Mirrors packages/engine/src/rules.ts.

struct PlaySituation {
    var hand: [Card]
    var trick: [PlayedCard]
    var completedTricks: [CompletedTrick]
    var trumpSuit: Suit?
    var revealed: Bool
    var isTrumpChooser: Bool
    var mustTrump: Bool
}

/// Until the trump is exposed the bidder may not lead the trump suit, unless
/// they hold nothing else or another player has already led it.
func trumpLeadBarred(_ s: PlaySituation) -> Bool {
    guard s.isTrumpChooser, !s.revealed, let trump = s.trumpSuit else { return false }
    return !s.completedTricks.contains { $0.cards.first?.card.suit == trump }
        && s.hand.contains { $0.suit != trump }
}

func legalPlays(_ s: PlaySituation) -> [Card] {
    guard let ledSuit = s.trick.first?.card.suit else {
        return trumpLeadBarred(s) ? s.hand.filter { $0.suit != s.trumpSuit } : s.hand
    }
    let followers = s.hand.filter { $0.suit == ledSuit }
    var options = followers.isEmpty ? s.hand : followers
    // Having called for the trump, the caller must play one if they hold one.
    if s.mustTrump, s.revealed, let trump = s.trumpSuit {
        let trumps = options.filter { $0.suit == trump }
        if !trumps.isEmpty { options = trumps }
    }
    // On a trumped kai, a player who cannot follow must overtrump or discard
    // another suit, unless lower trumps are all they hold.
    if let top = highestTrumpStrength(s), !options.contains(where: { $0.suit == ledSuit }) {
        let allowed = options.filter { $0.suit != s.trumpSuit || $0.strength > top }
        if !allowed.isEmpty { options = allowed }
    }
    return options
}

private func highestTrumpStrength(_ s: PlaySituation) -> Int? {
    guard s.revealed, let trump = s.trumpSuit, let led = s.trick.first?.card.suit else { return nil }
    return s.trick.filter { countsAsTrump($0, ledSuit: led, trumpSuit: trump) }.map(\.card.strength).max()
}

public let secondRoundMinBid = 24
public let partnerOvercallMinBid = 20
let voidAfterKai = 7

public func minNextBid(_ bidding: BiddingState, secondBatchDealt: Bool, seat: Seat) -> Int {
    guard let current = bidding.currentBid else {
        return secondBatchDealt ? secondRoundMinBid : bidding.minBid
    }
    var next = current + 1
    if isRaisingOverPartner(bidding, seat: seat) { next = max(next, partnerOvercallMinBid) }
    return secondBatchDealt ? max(next, secondRoundMinBid) : next
}

/// Base cards at stake: 20 to 23 doubles, 24 and up quadruples.
public func bidTierStake(_ bid: Int) -> Int {
    bid >= 24 ? 4 : bid >= 20 ? 2 : 1
}

/// A trump-suit card discarded before the exposure cannot win, but when the
/// trump suit itself was led every card that followed is a trump.
func countsAsTrump(_ played: PlayedCard, ledSuit: Suit, trumpSuit: Suit?) -> Bool {
    guard let trumpSuit, played.card.suit == trumpSuit else { return false }
    return ledSuit == trumpSuit || played.playedAfterReveal
}

/// The play winning a kai, complete or not. Pass the trump only once exposed.
public func winningPlay(_ cards: [PlayedCard], trumpSuit: Suit?) -> PlayedCard {
    let led = cards[0].card.suit
    let trumps = cards.filter { countsAsTrump($0, ledSuit: led, trumpSuit: trumpSuit) }
    let contenders = trumps.isEmpty ? cards.filter { $0.card.suit == led } : trumps
    return contenders.dropFirst().reduce(contenders[0]) { $1.card.strength > $0.card.strength ? $1 : $0 }
}

func resolveTrick(_ cards: [PlayedCard], trumpSuit: Suit?, trickNumber: Int) -> CompletedTrick {
    CompletedTrick(
        trickNumber: trickNumber,
        cards: cards,
        winnerSeat: winningPlay(cards, trumpSuit: trumpSuit).seat,
        points: cards.reduce(0) { $0 + $1.card.points }
    )
}
