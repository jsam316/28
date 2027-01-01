// Mirrors packages/engine/src/simulate.ts: the expert bot deals the unseen
// cards out in many plausible ways, plays each option to the end of the round
// with the ordinary heuristics, and picks the one that does best.

private struct SimState {
    var hands: [[Card]]
    var trick: TrickState
    var completed: [CompletedTrick]
    var trump: TrumpState
    var mustTrumpSeat: Seat?
    let bidderTeam: Team
    let bid: Int
    var points: [Int]
    var finished = false
    var voided = false

    func playableHand(_ seat: Seat) -> [Card] {
        guard trump.chosenBySeat == seat, !trump.revealed, let card = trump.card else { return hands[seat] }
        let rest = hands[seat].filter { $0 != card }
        return rest.isEmpty ? hands[seat] : rest
    }

    /// The parts of a view that the heuristics read.
    func view(_ seat: Seat, _ base: PlayerView) -> PlayerView {
        let playable = playableHand(seat)
        var view = base
        view.you = seat
        view.hand = hands[seat]
        view.trick = trick
        view.completedTricks = completed
        view.trump = trump
        if !trump.revealed && trump.chosenBySeat != seat {
            view.trump.suit = nil
            view.trump.card = nil
        }
        view.legalCards = legalPlays(
            PlaySituation(
                hand: playable,
                trick: trick.cards,
                completedTricks: completed,
                trumpSuit: trump.suit,
                revealed: trump.revealed,
                isTrumpChooser: trump.chosenBySeat == seat,
                mustTrump: mustTrumpSeat == seat
            ))
        if !trump.revealed, let led = trick.cards.first?.card.suit {
            view.canRequestTrumpReveal = !playable.contains { $0.suit == led }
        } else {
            view.canRequestTrumpReveal = false
        }
        return view
    }

    mutating func reveal(_ seat: Seat) {
        trump.revealed = true
        mustTrumpSeat = seat
    }

    mutating func play(_ seat: Seat, _ card: Card) {
        if trump.chosenBySeat == seat && trump.card == card { trump.revealed = true }
        hands[seat].removeAll { $0 == card }
        trick.cards.append(PlayedCard(seat: seat, card: card, playedAfterReveal: trump.revealed))
        if mustTrumpSeat == seat { mustTrumpSeat = nil }
        guard trick.cards.count == 4 else { return }

        let done = resolveTrick(
            trick.cards, trumpSuit: trump.revealed ? trump.suit : nil, trickNumber: trick.trickNumber)
        completed.append(done)
        points[teamOf(done.winnerSeat)] += done.points
        trick = TrickState(leadSeat: done.winnerSeat, trickNumber: trick.trickNumber + 1)
        if completed.count == 8 || points[1 - bidderTeam] > totalPoints - bid {
            finished = true
        } else if completed.count == voidAfterKai && !trump.revealed {
            finished = true
            voided = true
        }
    }

    mutating func playOut(_ base: PlayerView) {
        while !finished, let seat = trick.cards.last.map({ nextSeat($0.seat) }) ?? trick.leadSeat {
            var view = view(seat, base)
            if view.canRequestTrumpReveal && wantsTrumpReveal(view, .regular) {
                reveal(seat)
                view = self.view(seat, base)
            }
            play(seat, smartPlay(view, .regular))
        }
    }

    /// Winning the round moves base cards; points beyond that break ties.
    func score(_ team: Team) -> Int {
        if voided { return 50 }
        let made = points[bidderTeam] >= bid
        return (made == (bidderTeam == team) ? 100 : 0) + points[team]
    }
}

/// Deals the unseen cards to the other seats, honouring hand sizes, known
/// voids where possible, and a revealed trump still held by its chooser.
private func dealUnseen(_ view: PlayerView, _ random: RandomSource) -> [[Card]]? {
    let memory = TableMemory(view)
    let others = allSeats.filter { $0 != view.you }
    var need = view.handCounts
    var pool = memory.unseen
    var fixed: [[Card]] = [[], [], [], []]
    if let card = view.trump.card, let chooser = view.trump.chosenBySeat, chooser != view.you,
        let index = pool.firstIndex(of: card)
    {
        fixed[chooser].append(card)
        need[chooser] -= 1
        pool.remove(at: index)
    }

    attempts: for attempt in 0..<12 {
        var cards = pool
        shuffle(&cards, random)
        var dealt = fixed
        var remaining = need
        for card in cards {
            let options = others.filter {
                remaining[$0] > 0 && (attempt >= 8 || !memory.voids[$0].contains(card.suit))
            }
            if options.isEmpty { continue attempts }
            let seat = options[Int(random() * Double(options.count))]
            dealt[seat].append(card)
            remaining[seat] -= 1
        }
        return dealt
    }
    return nil
}

func monteCarloPlay(_ view: PlayerView, samples: Int, _ random: RandomSource) -> BotAction? {
    guard let bidder = view.bidding.currentBidderSeat, let bid = view.bidding.currentBid,
        let chooser = view.trump.chosenBySeat
    else { return nil }
    var candidates = view.legalCards.map(BotAction.play)
    if view.canRequestTrumpReveal { candidates.append(.reveal) }
    if candidates.count < 2 { return nil }

    let points = view.completedTricks.reduce(into: [0, 0]) { $0[teamOf($1.winnerSeat)] += $1.points }
    var totals = [Int](repeating: 0, count: candidates.count)
    var tried = false
    for _ in 0..<samples {
        guard var hands = dealUnseen(view, random) else { break }
        var trump = view.trump
        if trump.suit == nil {
            // The chooser set aside a trump, so guess one of their cards.
            let theirs = hands[chooser]
            if theirs.isEmpty { continue }
            let guess = theirs[Int(random() * Double(theirs.count))]
            trump.card = guess
            trump.suit = guess.suit
        }
        tried = true
        hands[view.you] = view.hand
        let start = SimState(
            hands: hands, trick: view.trick, completed: view.completedTricks, trump: trump,
            bidderTeam: teamOf(bidder), bid: bid, points: points)
        for (index, action) in candidates.enumerated() {
            var sim = start
            if case .play(let card) = action {
                sim.play(view.you, card)
            } else {
                sim.reveal(view.you)
                sim.play(view.you, smartPlay(sim.view(view.you, view), .regular))
            }
            sim.playOut(view)
            totals[index] += sim.score(teamOf(view.you))
        }
    }
    guard tried else { return nil }
    return candidates[totals.firstIndex(of: totals.max()!)!]
}
