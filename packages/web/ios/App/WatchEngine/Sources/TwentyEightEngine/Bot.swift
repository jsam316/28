// Mirrors packages/engine/src/bot.ts.

public enum BotAction: Equatable, Sendable {
    case bid(BidAction)
    case redeal
    case trump(Card)
    case reveal
    case play(Card)
}

/// A steady wobble per hand, so a bot does not change its mind between turns.
private func stableJitter(_ cards: [Card]) -> Double {
    let key = cards.map { $0.rank.rawValue + $0.suit.rawValue }.sorted().joined(separator: "|")
    var hash: Int32 = 0
    for unit in key.utf16 { hash = hash &* 31 &+ Int32(unit) }
    return Double(hash.magnitude % 300) / 100 - 1.5
}

private func decideBid(_ view: PlayerView, _ profile: DifficultyProfile) -> BotAction {
    // The opener cannot pass.
    if !view.secondBatchDealt && !view.bidding.started { return .bid(.bid(view.bidding.minBid)) }

    // A player wearing a kunukku pushes a little harder to win it off.
    let redemption = view.kunukku[view.you] > 0 ? 1.0 : 0
    let worth =
        expectedPoints(view.hand) - profile.caution + stableJitter(view.hand) * profile.jitterScale + redemption
    let willing = Int(worth + 0.5)  // always positive, so this rounds
    let next = minNextBid(view.bidding, secondBatchDealt: view.secondBatchDealt, seat: view.you)
    return .bid(next > view.bidding.maxBid || willing < next ? .pass : .bid(next))
}

private func decideTrump(_ view: PlayerView, _ profile: DifficultyProfile, _ random: RandomSource) -> BotAction {
    var suit = bestTrumpSuit(view.hand).suit
    if profile.mistakeChance > 0 && random() < profile.mistakeChance {
        let held = Suit.allCases.filter { suit in view.hand.contains { $0.suit == suit } }
        suit = held[Int(random() * Double(held.count))]
    }
    // The lowest card: high trumps are worth more in hand.
    return .trump(lowest(of: suit, in: view.hand) ?? view.hand[0])
}

private func decidePlay(_ view: PlayerView, _ profile: DifficultyProfile, _ random: RandomSource) -> BotAction {
    let legal = view.legalCards
    if legal.count > 1 && profile.mistakeChance > 0 && random() < profile.mistakeChance {
        return .play(legal[Int(random() * Double(legal.count))])
    }
    if profile.samples > 0, legal.count > 1,
        let best = monteCarloPlay(view, samples: profile.samples, random)
    {
        return best
    }
    if view.canRequestTrumpReveal && wantsTrumpReveal(view, profile) { return .reveal }
    return .play(smartPlay(view, profile))
}

/// What a bot does with the turn. Nil only when the round is over.
public func decideBotAction(
    _ view: PlayerView,
    _ difficulty: BotDifficulty,
    random: RandomSource = secureRandom
) -> BotAction? {
    switch view.phase {
    case .bidding: view.canDemandRedeal ? .redeal : decideBid(view, difficulty.profile)
    case .trumpSelection: decideTrump(view, difficulty.profile, random)
    case .playing: decidePlay(view, difficulty.profile, random)
    case .roundEnd: nil
    }
}

extension GameState {
    public mutating func apply(_ action: BotAction, by seat: Seat, random: RandomSource = secureRandom) throws {
        switch action {
        case .bid(let bid): try placeBid(seat, bid, random: random)
        case .redeal: try demandRedeal(seat, random: random)
        case .trump(let card): try chooseTrump(seat, card, random: random)
        case .reveal: try requestTrumpReveal(seat)
        case .play(let card): try playCard(seat, card, random: random)
        }
    }
}
