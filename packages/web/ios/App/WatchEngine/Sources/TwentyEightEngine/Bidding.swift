// Mirrors packages/engine/src/bidding.ts.

func isRaisingOverPartner(_ bidding: BiddingState, seat: Seat) -> Bool {
    guard let bidder = bidding.currentBidderSeat else { return false }
    return bidder != seat && teamOf(bidder) == teamOf(seat)
}

extension GameState {
    public mutating func placeBid(_ seat: Seat, _ action: BidAction, random: RandomSource = secureRandom) throws {
        guard phase == .bidding else { throw RuleError("Not in bidding phase") }
        guard bidding.turnSeat == seat else { throw RuleError("Not your turn to bid") }
        guard !bidding.passed[seat] else { throw RuleError("You already passed") }

        switch action {
        case .pass:
            if !secondBatchDealt && !bidding.started {
                throw RuleError("The opening bidder must bid at least \(bidding.minBid)")
            }
            bidding.passed[seat] = true
            bidding.started = true
            note("\(names[seat]) passes.")
            advanceBidding(random)

        case .bid(let value):
            let raising = isRaisingOverPartner(bidding, seat: seat)
            let minimum = minNextBid(bidding, secondBatchDealt: secondBatchDealt, seat: seat)
            if value < minimum {
                throw RuleError(
                    raising && value <= bidding.maxBid
                        ? "Raising over your partner requires a bid of at least \(minimum)"
                        : "Bid must be at least \(minimum)"
                )
            }
            guard value <= bidding.maxBid else { throw RuleError("Bid cannot exceed \(bidding.maxBid)") }
            bidding.currentBid = value
            bidding.currentBidderSeat = seat
            bidding.started = true
            note("\(names[seat]) bids \(value).")
            if let previous = trump.chosenBySeat, previous != seat {
                note(
                    "\(names[seat]) takes over the bid — \(names[previous])'s set-aside card returns to their hand and is no longer the trump."
                )
            }
            // Every leading bid is followed by setting a trump card aside.
            phase = .trumpSelection
        }
    }

    public mutating func chooseTrump(_ seat: Seat, _ card: Card, random: RandomSource = secureRandom) throws {
        guard phase == .trumpSelection else { throw RuleError("Not in trump selection phase") }
        guard bidding.currentBidderSeat == seat else {
            throw RuleError("Only the current high bidder chooses trump")
        }
        guard hands[seat].contains(card) else { throw RuleError("Trump card must be one of your own cards") }
        trump = TrumpState(suit: card.suit, card: card, chosenBySeat: seat)
        note("\(names[seat]) sets a trump card aside (concealed).")
        advanceBidding(random)
    }

    /// Moves to the next seat still to speak, or closes the bidding.
    private mutating func advanceBidding(_ random: RandomSource) {
        // The opener must bid, so by now there is always a bidder.
        guard let bidder = bidding.currentBidderSeat, let bid = bidding.currentBid else { return }
        let stillToSpeak = allSeats.contains { !bidding.passed[$0] && $0 != bidder }
        if !stillToSpeak || bid == bidding.maxBid {
            note("Bidding closed. \(names[bidder]) holds the bid at \(bid).")
            concludeBidding(random)
            return
        }
        var next = nextSeat(bidding.turnSeat)
        while bidding.passed[next] || next == bidder { next = nextSeat(next) }
        bidding.turnSeat = next
        phase = .bidding
    }

    private mutating func concludeBidding(_ random: RandomSource) {
        let opener = nextSeat(dealerSeat)
        if secondBatchDealt {
            note("Play begins.")
            phase = .playing
            trick = TrickState(leadSeat: opener)
            return
        }
        for seat in allSeats { hands[seat] += stock[seat] }
        stock = [[], [], [], []]
        if let holder = allSeats.first(where: { hands[$0].filter { $0.rank == .jack }.count == 4 }) {
            redeal(reason: "\(names[holder]) shows all four Jacks — the hand is redealt.", random)
            return
        }
        secondBatchDealt = true
        bidding.passed = [false, false, false, false]
        bidding.turnSeat = opener
        phase = .bidding
        note("The rest of the hand is dealt. \(names[opener]) opens the second bidding round (24+).")
    }
}
