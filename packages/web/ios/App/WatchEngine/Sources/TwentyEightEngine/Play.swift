// Mirrors packages/engine/src/play.ts and view.ts.

extension GameState {
    private var seatToPlay: Seat? {
        trick.cards.last.map { nextSeat($0.seat) } ?? trick.leadSeat
    }

    public var currentActor: Seat? {
        switch phase {
        case .bidding: bidding.turnSeat
        case .trumpSelection: bidding.currentBidderSeat
        case .playing: seatToPlay
        case .roundEnd: nil
        }
    }

    /// The bidder's set-aside card is held back while concealed, and does not
    /// count for following suit, unless it is the only card they have left.
    private func playableHand(_ seat: Seat) -> [Card] {
        guard trump.chosenBySeat == seat, !trump.revealed, let card = trump.card else { return hands[seat] }
        let rest = hands[seat].filter { $0 != card }
        return rest.isEmpty ? hands[seat] : rest
    }

    private func situation(_ seat: Seat) -> PlaySituation {
        PlaySituation(
            hand: playableHand(seat),
            trick: trick.cards,
            completedTricks: completedTricks,
            trumpSuit: trump.suit,
            revealed: trump.revealed,
            isTrumpChooser: trump.chosenBySeat == seat,
            mustTrump: mustTrumpSeat == seat
        )
    }

    public func legalCards(_ seat: Seat) -> [Card] {
        guard phase == .playing, seatToPlay == seat else { return [] }
        return legalPlays(situation(seat))
    }

    public func canRequestTrumpReveal(_ seat: Seat) -> Bool {
        guard phase == .playing, !trump.revealed, seatToPlay == seat,
            let led = trick.cards.first?.card.suit
        else { return false }
        return !playableHand(seat).contains { $0.suit == led }
    }

    public mutating func requestTrumpReveal(_ seat: Seat) throws {
        guard phase == .playing else { throw RuleError("Not in playing phase") }
        guard !trump.revealed else { throw RuleError("Trump already revealed") }
        guard seatToPlay == seat else { throw RuleError("You can only call for trump on your turn") }
        guard !trick.cards.isEmpty else { throw RuleError("Cannot call for trump when leading") }
        guard canRequestTrumpReveal(seat) else {
            throw RuleError("You must be void in the led suit to call for trump")
        }
        trump.revealed = true
        mustTrumpSeat = seat
        note("\(names[seat]) calls for trump. The trump card is \(trump.card?.label ?? "").")
    }

    public mutating func playCard(_ seat: Seat, _ card: Card, random: RandomSource = secureRandom) throws {
        guard phase == .playing else { throw RuleError("Not in playing phase") }
        guard seatToPlay == seat else { throw RuleError("Not your turn to play") }
        guard hands[seat].contains(card) else { throw RuleError("Card not in hand") }
        let situation = situation(seat)
        guard legalPlays(situation).contains(card) else {
            throw RuleError(
                mustTrumpSeat == seat
                    ? "Having called for the trump, you must play a trump"
                    : trick.cards.isEmpty && trumpLeadBarred(situation) && situation.hand.contains(card)
                        ? "You cannot lead the trump suit until the trump is exposed"
                        : "Illegal card: must follow suit if possible"
            )
        }

        // The bidder's last card is the set-aside trump: playing it exposes it.
        if !trump.revealed, trump.chosenBySeat == seat, trump.card == card {
            trump.revealed = true
            note("\(names[seat]) is forced to expose the trump: \(card.label).")
        }
        hands[seat].removeAll { $0 == card }
        trick.cards.append(PlayedCard(seat: seat, card: card, playedAfterReveal: trump.revealed))
        note("\(names[seat]) plays \(card.label).")
        if mustTrumpSeat == seat { mustTrumpSeat = nil }
        if trick.cards.count == 4 { finishTrick(random) }
    }

    private mutating func finishTrick(_ random: RandomSource) {
        let activeTrump = trump.revealed ? trump.suit : nil
        let done = resolveTrick(trick.cards, trumpSuit: activeTrump, trickNumber: trick.trickNumber)
        completedTricks.append(done)
        let winner = winningPlay(trick.cards, trumpSuit: activeTrump)
        let byTrump = countsAsTrump(winner, ledSuit: trick.cards[0].card.suit, trumpSuit: activeTrump)
        note(
            "\(names[done.winnerSeat]) wins the kai (\(done.points) pts)\(byTrump ? " with the trump \(winner.card.label)" : "")."
        )

        if completedTricks.count == 8 {
            finishRound()
            return
        }
        // Stop as soon as the defenders hold too much for the bid to be made.
        if let bidder = bidding.currentBidderSeat, let bid = bidding.currentBid {
            let defenderPoints = pointsCaptured[1 - teamOf(bidder)]
            if defenderPoints > totalPoints - bid {
                note(
                    "Defenders have \(defenderPoints) pts — the bid of \(bid) can no longer be made. The round ends early."
                )
                finishRound()
                return
            }
        }
        if completedTricks.count == voidAfterKai && !trump.revealed {
            redeal(
                reason: "Nobody called for the trump in the first \(voidAfterKai) kai — the round is void and dealt again.",
                random
            )
            return
        }
        trick = TrickState(leadSeat: done.winnerSeat, trickNumber: trick.trickNumber + 1)
    }

    /// Points each team has taken so far this round.
    public var pointsCaptured: [Int] {
        completedTricks.reduce(into: [0, 0]) { $0[teamOf($1.winnerSeat)] += $1.points }
    }

    public func view(for seat: Seat) -> PlayerView {
        var visibleTrump = trump
        if !trump.revealed && trump.chosenBySeat != seat {
            visibleTrump.suit = nil
            visibleTrump.card = nil
        }
        return PlayerView(
            you: seat,
            phase: phase,
            hand: hands[seat],
            handCounts: hands.map(\.count),
            secondBatchDealt: secondBatchDealt,
            bidding: bidding,
            trump: visibleTrump,
            trick: trick,
            completedTricks: completedTricks,
            canRequestTrumpReveal: canRequestTrumpReveal(seat),
            canDemandRedeal: canDemandRedeal(seat),
            legalCards: legalCards(seat),
            kunukku: kunukku
        )
    }
}
