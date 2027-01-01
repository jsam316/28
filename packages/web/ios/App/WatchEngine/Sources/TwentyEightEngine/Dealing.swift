// Mirrors packages/engine/src/deck.ts and dealing.ts.

let fullDeck: [Card] = Suit.allCases.flatMap { suit in Rank.allCases.map { Card($0, suit) } }

func shuffle<T>(_ items: inout [T], _ random: RandomSource) {
    for i in stride(from: items.count - 1, to: 0, by: -1) {
        items.swapAt(i, Int(random() * Double(i + 1)))
    }
}

extension GameState {
    /// A new match. Seat 0 deals first, so seat 1 opens the bidding.
    public static func new(
        names: [String],
        baseCardsPerTeam: Int = 6,
        random: RandomSource = secureRandom
    ) -> GameState {
        precondition(names.count == 4)
        var state = GameState(
            names: names,
            dealerSeat: 0,
            phase: .bidding,
            hands: [],
            stock: [],
            bidding: BiddingState(turnSeat: 1, minBid: 14, maxBid: 28),
            trick: TrickState(),
            baseCards: [baseCardsPerTeam, baseCardsPerTeam],
            totalBaseCards: baseCardsPerTeam * 2,
            roundNumber: 1,
            log: [],
            kunukku: [0, 0, 0, 0]
        )
        state.deal(random)
        return state
    }

    /// Deals this round afresh; the score carries over.
    private mutating func deal(_ random: RandomSource) {
        var deck = fullDeck
        shuffle(&deck, random)
        hands = [[], [], [], []]
        stock = [[], [], [], []]
        // Four cards each, one at a time from the dealer's right, then four more
        // held back until the first round of bidding is over.
        for index in 0..<32 {
            let seat = (dealerSeat + 1 + index) % 4
            let card = deck.removeLast()
            if index < 16 { hands[seat].append(card) } else { stock[seat].append(card) }
        }
        let opener = nextSeat(dealerSeat)
        phase = .bidding
        secondBatchDealt = false
        bidding = BiddingState(turnSeat: opener, minBid: bidding.minBid, maxBid: bidding.maxBid)
        trump = TrumpState()
        trick = TrickState()
        completedTricks = []
        mustTrumpSeat = nil
        note("Round \(roundNumber): cards dealt. \(names[opener]) opens the bidding.")
    }

    public mutating func startNextRound(random: RandomSource = secureRandom) throws {
        guard phase == .roundEnd else { throw RuleError("The round is not over yet") }
        dealerSeat = nextSeat(dealerSeat)
        roundNumber += 1
        log = []
        deal(random)
    }

    /// The opener may throw in a first hand with no points, before any bid.
    public func canDemandRedeal(_ seat: Seat) -> Bool {
        phase == .bidding && !secondBatchDealt && !bidding.started && bidding.turnSeat == seat
            && hands[seat].allSatisfy { $0.points == 0 }
    }

    /// The same dealer deals the same round again.
    mutating func redeal(reason: String, _ random: RandomSource) {
        note(reason)
        deal(random)
    }

    public mutating func demandRedeal(_ seat: Seat, random: RandomSource = secureRandom) throws {
        guard canDemandRedeal(seat) else { throw RuleError("You cannot demand a redeal right now") }
        redeal(reason: "\(names[seat]) has no point cards and demands a redeal.", random)
    }
}
