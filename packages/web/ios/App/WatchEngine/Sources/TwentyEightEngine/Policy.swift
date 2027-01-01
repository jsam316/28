// Mirrors packages/engine/src/tracking.ts and policy.ts: what a careful player
// remembers, and the playing heuristics every bot shares.

public enum BotDifficulty: String, Codable, CaseIterable, Sendable {
    case rookie, regular, expert
}

struct DifficultyProfile {
    var caution: Double
    var jitterScale: Double
    var mistakeChance: Double
    var feedsPartner: Bool
    var tracking: Bool
    /// Deals of the unseen cards to try per decision; 0 turns simulation off.
    var samples = 0

    static let regular = DifficultyProfile(
        caution: 0, jitterScale: 1, mistakeChance: 0, feedsPartner: true, tracking: false)
}

extension BotDifficulty {
    var profile: DifficultyProfile {
        switch self {
        case .rookie:
            DifficultyProfile(
                caution: -1, jitterScale: 2.6, mistakeChance: 0.22, feedsPartner: false, tracking: false)
        case .regular:
            .regular
        case .expert:
            DifficultyProfile(
                caution: 0.5, jitterScale: 0.35, mistakeChance: 0, feedsPartner: true, tracking: true, samples: 16)
        }
    }
}

struct TableMemory {
    var voids: [Set<Suit>] = [[], [], [], []]
    /// Cards neither played nor in the viewer's hand.
    var unseen: [Card]

    init(_ view: PlayerView) {
        var gone = Set(view.hand)
        for cards in view.completedTricks.map(\.cards) + [view.trick.cards] {
            guard let led = cards.first?.card.suit else { continue }
            for played in cards {
                gone.insert(played.card)
                if played.card.suit != led { voids[played.seat].insert(led) }
            }
        }
        unseen = fullDeck.filter { !gone.contains($0) }
    }

    /// True when no unseen card of the suit beats this one.
    func isBoss(_ card: Card) -> Bool {
        !unseen.contains { $0.suit == card.suit && $0.strength > card.strength }
    }

    func anyUnseen(_ suit: Suit) -> Bool { unseen.contains { $0.suit == suit } }
}

// `min(by:)` keeps the first of equals, like taking the head of a stable sort.
private func weaker(_ a: Card, _ b: Card) -> Bool { a.strength < b.strength }
private func stronger(_ a: Card, _ b: Card) -> Bool { a.strength > b.strength }
private func cheaper(_ a: Card, _ b: Card) -> Bool { (a.points, a.strength) < (b.points, b.strength) }
private func juicier(_ a: Card, _ b: Card) -> Bool { (a.points, a.strength) > (b.points, b.strength) }

func handValue(_ hand: [Card], trump: Suit) -> Double {
    var score = 0.0
    for card in hand {
        if card.suit == trump {
            score += 3
            switch card.rank {
            case .jack: score += 5
            case .nine: score += 3
            case .ace: score += 2
            case .ten: score += 1
            default: break
            }
        } else {
            switch card.rank {
            case .jack: score += 4
            case .nine: score += 2
            case .ace: score += 1
            default: break
            }
        }
        score += 0.5 * Double(card.points)
    }
    for suit in Suit.allCases where suit != trump && !hand.contains(where: { $0.suit == suit }) {
        score += 1.5
    }
    return score
}

func bestTrumpSuit(_ hand: [Card]) -> (suit: Suit, score: Double) {
    var best = (suit: Suit.spades, score: -1.0)
    for suit in Suit.allCases {
        let score = handValue(hand, trump: suit)
        if score > best.score { best = (suit, score) }
    }
    return best
}

/// Points a declaring team can expect, fitted in the original by simulation.
func expectedPoints(_ hand: [Card]) -> Double {
    let score = bestTrumpSuit(hand).score
    return hand.count >= 8 ? 3.3 + 0.51 * score : 9.1 + 0.37 * score
}

func lowest(of suit: Suit, in hand: [Card]) -> Card? {
    hand.filter { $0.suit == suit }.min(by: weaker)
}

private struct TrickContext {
    let profile: DifficultyProfile
    let memory: TableMemory?
    let legal: [Card]
    let activeTrump: Suit?
    let ledSuit: Suit
    let best: PlayedCard
    let partnerWinning: Bool
    let isLast: Bool
    let opponentsAfter: [Seat]
    let trickPoints: Int

    init(_ view: PlayerView, _ profile: DifficultyProfile, _ memory: TableMemory?) {
        let cards = view.trick.cards
        self.profile = profile
        self.memory = memory
        legal = view.legalCards
        activeTrump = view.trump.revealed ? view.trump.suit : nil
        ledSuit = cards[0].card.suit
        best = winningPlay(cards, trumpSuit: activeTrump)
        partnerWinning = teamOf(best.seat) == teamOf(view.you)
        let after = (0..<(3 - cards.count)).map { (view.you + 1 + $0) % 4 }
        isLast = after.isEmpty
        opponentsAfter = after.filter { teamOf($0) != teamOf(view.you) }
        trickPoints = cards.reduce(0) { $0 + $1.card.points }
    }

    var partnerIsSafe: Bool {
        if isLast { return true }
        let bestIsTrump = activeTrump != nil && best.card.suit == activeTrump
        guard let memory else { return best.card.rank == .jack && (bestIsTrump || activeTrump == nil) }
        if !memory.isBoss(best.card) { return false }
        if bestIsTrump { return true }
        // A boss card in a plain suit can still be ruffed by a void opponent.
        return !opponentsAfter.contains {
            memory.voids[$0].contains(ledSuit) && (activeTrump.map(memory.anyUnseen) ?? true)
        }
    }

    var ruffThreat: Bool {
        guard let memory, let activeTrump, memory.anyUnseen(activeTrump) else { return false }
        return opponentsAfter.contains { memory.voids[$0].contains(ledSuit) }
    }

    func follow() -> Card {
        let followers = legal.filter { $0.suit == ledSuit }
        let cheapest = followers.min(by: cheaper)!
        if partnerWinning {
            return profile.feedsPartner && partnerIsSafe ? followers.min(by: juicier)! : cheapest
        }
        let winners = followers.filter { $0.strength > best.card.strength }.sorted(by: weaker)
        guard let winner = winners.first else { return cheapest }
        if ruffThreat && trickPoints <= 1 { return cheapest }
        if let memory, !isLast, !memory.isBoss(winner),
            opponentsAfter.contains(where: { !memory.voids[$0].contains(ledSuit) }),
            let boss = winners.first(where: memory.isBoss), trickPoints + boss.points >= 2
        {
            return boss
        }
        return winner
    }

    func discard() -> Card {
        let nonTrump = activeTrump == nil ? legal : legal.filter { $0.suit != activeTrump }
        let pool = nonTrump.isEmpty ? legal : nonTrump
        let cheapest = pool.min(by: cheaper)!
        if partnerWinning {
            return profile.feedsPartner && partnerIsSafe ? pool.min(by: juicier)! : cheapest
        }
        guard let activeTrump else { return cheapest }
        // Ruffing only works once the trump has been revealed.
        let trumps = legal.filter { $0.suit == activeTrump }
        let toBeat = best.card.suit == activeTrump ? best.card.strength : -1
        let winners = trumps.filter { $0.strength > toBeat }.sorted(by: weaker)
        guard let winner = winners.first,
            trickPoints > 0 || trumps.count >= 3 || legal.count <= 2 || !profile.tracking
        else { return cheapest }
        if let memory, !isLast {
            let overruff =
                opponentsAfter.contains { memory.voids[$0].contains(ledSuit) }
                && memory.unseen.contains { $0.suit == activeTrump && $0.strength > winner.strength }
            if overruff, let boss = winners.first(where: memory.isBoss) { return boss }
        }
        return winner
    }
}

private func chooseLead(_ view: PlayerView, _ profile: DifficultyProfile, _ memory: TableMemory?) -> Card {
    let legal = view.legalCards
    let activeTrump = view.trump.revealed ? view.trump.suit : nil
    let myTeam = teamOf(view.you)

    if let memory {
        // Draw trumps when our side declared and this hand holds the boss.
        if let activeTrump, let chooser = view.trump.chosenBySeat, teamOf(chooser) == myTeam {
            let trumps = legal.filter { $0.suit == activeTrump }
            if trumps.count >= 2, let top = trumps.min(by: stronger), memory.isBoss(top),
                memory.anyUnseen(activeTrump)
            {
                return top
            }
        }
        // Cash a boss card in a suit no opponent is known to be void in.
        let safeBosses = legal.filter { card in
            card.suit != activeTrump && memory.isBoss(card)
                && !allSeats.contains { teamOf($0) != myTeam && memory.voids[$0].contains(card.suit) }
        }
        if let boss = safeBosses.min(by: juicier) { return boss }
    }

    // Otherwise lead from the longest suit that is not a known trump: its top
    // card if that is a likely winner, else its cheapest.
    var suit = legal[0].suit
    var longest = 0
    for candidate in Suit.allCases where candidate != view.trump.suit {
        let count = legal.filter { $0.suit == candidate }.count
        if count > longest { (suit, longest) = (candidate, count) }
    }
    let candidates = legal.filter { $0.suit == suit }
    if candidates.contains(where: { [.jack, .nine, .ace].contains($0.rank) }) {
        return candidates.min(by: stronger)!
    }
    return candidates.min(by: profile.feedsPartner ? cheaper : weaker)!
}

func smartPlay(_ view: PlayerView, _ profile: DifficultyProfile) -> Card {
    let legal = view.legalCards
    if legal.count == 1 { return legal[0] }
    let memory = profile.tracking ? TableMemory(view) : nil
    if view.trick.cards.isEmpty { return chooseLead(view, profile, memory) }
    let context = TrickContext(view, profile, memory)
    return legal.contains { $0.suit == context.ledSuit } ? context.follow() : context.discard()
}

/// Whether a bot void in the led suit should call for the concealed trump.
func wantsTrumpReveal(_ view: PlayerView, _ profile: DifficultyProfile) -> Bool {
    let cards = view.trick.cards
    let activeTrump = view.trump.revealed ? view.trump.suit : nil
    if !cards.isEmpty, teamOf(winningPlay(cards, trumpSuit: activeTrump).seat) == teamOf(view.you) {
        return false
    }
    let trickPoints = cards.reduce(0) { $0 + $1.card.points }
    if let trump = view.trump.suit {
        let trumps = view.hand.filter { $0.suit == trump }.count
        if trumps == 0 { return false }
        return !profile.tracking || trickPoints > 0 || trumps >= 3
    }
    return !profile.tracking || trickPoints > 0 || view.hand.count <= 3
}
