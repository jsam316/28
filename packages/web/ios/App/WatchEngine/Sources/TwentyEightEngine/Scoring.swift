// Mirrors packages/engine/src/scoring.ts.

public func teamLabel(_ team: Team) -> String { team == 0 ? "A" : "B" }

extension GameState {
    /// Settles a finished round: the bid, the base cards and the kunukku clips.
    mutating func finishRound() {
        guard let bidder = bidding.currentBidderSeat, let bid = bidding.currentBid else { return }
        let points = pointsCaptured
        let biddingTeam = teamOf(bidder)
        let made = points[biddingTeam] >= bid
        let fullKai = completedTricks.filter { teamOf($0.winnerSeat) == biddingTeam }.count == 8

        // The losing team hands over base cards, as many as the bid staked.
        let winner = made ? biddingTeam : 1 - biddingTeam
        let loser = 1 - winner
        let loserEnteredAtZero = baseCards[loser] == 0
        let stake = bidTierStake(bid)
        let transferred = min(stake, baseCards[loser])
        baseCards[loser] -= transferred
        baseCards[winner] += transferred

        let clipsBefore = kunukku
        var marked: [Seat] = []
        var cleared: [Seat] = []
        var doubled: [Seat] = []
        func addClip(_ seat: Seat) {
            guard kunukku[seat] < 2 else { return }
            kunukku[seat] += 1
            if kunukku[seat] == 1 { marked.append(seat) } else { doubled.append(seat) }
        }

        // Only a made bid sheds clips: one per staked card, bidder first.
        if made {
            var removable = stake
            for seat in [bidder, partnerOf(bidder)] {
                while removable > 0 && kunukku[seat] > 0 {
                    kunukku[seat] -= 1
                    removable -= 1
                    if !cleared.contains(seat) { cleared.append(seat) }
                }
            }
        }
        // A team stripped of its last base card is clipped, both players.
        let strippedToZero = transferred > 0 && baseCards[loser] == 0
        if strippedToZero {
            for seat in allSeats where teamOf(seat) == loser { addClip(seat) }
        }
        // A clipped bidder who fails takes another, or the partner does.
        if !made && clipsBefore[bidder] > 0 {
            addClip(kunukku[bidder] < 2 ? bidder : partnerOf(bidder))
        }

        note(
            made
                ? "Bidding team captured \(points[biddingTeam]) pts (needed \(bid)) — bid made\(fullKai ? " with a FULL KAI (all 8 kai)!" : ".")"
                : "Bidding team captured only \(points[biddingTeam]) pts (needed \(bid)) — bid failed."
        )
        let reason = bid >= 24 ? " (stakes: 24+ bid, quadruple)" : bid >= 20 ? " (stakes: 20+ bid, double)" : ""
        note(
            transferred > 0
                ? "Team \(teamLabel(loser)) hands over \(transferred) base card\(transferred > 1 ? "s" : "")\(reason). Base cards: Team A \(baseCards[0]) - Team B \(baseCards[1])."
                : "Team \(teamLabel(loser)) has no base cards left to hand over."
        )
        for seat in marked { note("\(names[seat]) wears a kunukku clip!") }
        for seat in cleared { note("\(names[seat]) sheds a kunukku clip!") }
        for seat in doubled { note("\(names[seat]) takes a second kunukku clip!") }
        if strippedToZero {
            note(
                "Team \(teamLabel(loser)) is stripped of base cards — kunukku state! They must win a round to survive."
            )
        }

        // A stripped team that loses again is broken: share the cards out again.
        if loserEnteredAtZero {
            let half = totalBaseCards / 2
            baseCards = [half, half]
            note(
                "Team \(teamLabel(loser)) had nothing left to give — Team \(teamLabel(winner)) breaks them! The base cards are shared out again, \(half) each."
            )
        }

        lastResult = RoundResult(
            roundNumber: roundNumber,
            biddingTeam: biddingTeam,
            bid: bid,
            pointsCaptured: points,
            made: made,
            fullKai: fullKai,
            roundWinnerTeam: winner,
            cardsTransferred: transferred,
            baseCardsAfter: baseCards,
            kunukkuMarked: marked,
            kunukkuCleared: cleared,
            kunukkuDoubled: doubled,
            brokenTeam: loserEnteredAtZero ? loser : nil
        )
        phase = .roundEnd
        trump.revealed = true
    }
}
