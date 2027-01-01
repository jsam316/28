// Plays seeded games with the Swift engine and prints every position, in the
// same format as parity/trace.ts. See parity/check.sh.
import TwentyEightEngine

var random = seededRandom(0)

func id(_ card: Card) -> String { card.rank.rawValue + card.suit.rawValue }
func ids(_ cards: [Card]) -> String { cards.map(id).joined(separator: ",") }
func opt<T>(_ value: T?) -> String { value.map { "\($0)" } ?? "-" }
func list<T>(_ values: [T], _ separator: String = ",") -> String {
    values.map { "\($0)" }.joined(separator: separator)
}

func describe(_ s: GameState) -> String {
    let b = s.bidding
    var result = "-"
    if let r = s.lastResult {
        result =
            "\(r.roundNumber) \(r.biddingTeam) \(r.bid) \(list(r.pointsCaptured)) \(r.made) \(r.fullKai) \(r.roundWinnerTeam) "
            + "\(r.cardsTransferred) \(list(r.baseCardsAfter)) \(list(r.kunukkuMarked)) \(list(r.kunukkuCleared)) "
            + "\(list(r.kunukkuDoubled)) \(opt(r.brokenTeam))"
    }
    let trick = s.trick.cards.map { "\($0.seat)\(id($0.card))\($0.playedAfterReveal)" }
    let fields: [String] = [
        s.phase.rawValue,
        "\(s.dealerSeat)",
        "\(s.roundNumber)",
        list(s.hands.map(ids), "/"),
        list(s.stock.map(ids), "/"),
        "\(s.secondBatchDealt)",
        "\(b.turnSeat) \(opt(b.currentBid)) \(opt(b.currentBidderSeat)) \(list(b.passed)) \(b.started)",
        "\(opt(s.trump.suit?.rawValue)) \(opt(s.trump.card.map(id))) \(opt(s.trump.chosenBySeat)) \(s.trump.revealed)",
        "\(opt(s.trick.leadSeat)) \(s.trick.trickNumber) \(list(trick))",
        list(s.completedTricks.map { "\($0.winnerSeat):\($0.points)" }),
        list(s.baseCards, "-"),
        list(s.kunukku, ""),
        opt(s.mustTrumpSeat),
        result,
        list(s.log, " / "),
    ]
    return fields.joined(separator: "|")
}

func randomAction(_ s: GameState, _ seat: Seat) -> BotAction {
    let view = s.view(for: seat)
    func pick(_ cards: [Card]) -> Card { cards[Int(random() * Double(cards.count))] }
    if s.phase == .trumpSelection { return .trump(pick(view.hand)) }
    if s.phase == .playing {
        if view.canRequestTrumpReveal && random() < 0.3 { return .reveal }
        return .play(pick(view.legalCards))
    }
    if view.canDemandRedeal && random() < 0.5 { return .redeal }
    let b = s.bidding
    let least = minNextBid(b, secondBatchDealt: s.secondBatchDealt, seat: seat)
    if least <= b.maxBid && (!b.started || random() < 0.25) {
        return .bid(.bid(least + Int(random() * Double(min(3, b.maxBid - least + 1)))))
    }
    return .bid(.pass)
}

func refusals(_ s: GameState) -> String {
    var messages: [String] = []
    for seat in allSeats {
        let moves: [BotAction] =
            [
                .bid(.pass), .bid(.bid(13)), .bid(.bid(19)), .bid(.bid(29)), .redeal,
                .trump(Card(.jack, .spades)), .reveal, .play(Card(.seven, .diamonds)),
            ] + s.hands[seat].map(BotAction.play)
        for move in moves {
            var copy = s
            do {
                try copy.apply(move, by: seat, random: seededRandom(0))
                messages.append("ok")
            } catch {
                messages.append((error as? RuleError)?.message ?? "\(error)")
            }
        }
    }
    return messages.joined(separator: ";")
}

let games = Int(CommandLine.arguments[1])!
let rounds = Int(CommandLine.arguments[2])!
for game in 0..<games {
    random = seededRandom(UInt32(game * 7919 + 1))
    let difficulty: BotDifficulty? = game % 4 == 3 ? nil : BotDifficulty.allCases[game % 4]
    var s = GameState.new(
        names: ["You", "Anitha", "Rajan", "Deepa"], baseCardsPerTeam: [3, 6, 9][game % 3], random: random)
    print("game \(game) \(difficulty?.rawValue ?? "random")")
    print(describe(s))
    while s.phase != .roundEnd || s.roundNumber < rounds {
        if let seat = s.currentActor {
            let view = s.view(for: seat)
            print("\(seat) \(ids(view.legalCards)) \(view.canRequestTrumpReveal) \(view.canDemandRedeal)")
            if difficulty == nil { print(refusals(s)) }
            let action = difficulty.flatMap { decideBotAction(view, $0, random: random) } ?? randomAction(s, seat)
            try s.apply(action, by: seat, random: random)
        } else {
            try s.startNextRound(random: random)
        }
        print(describe(s))
    }
}
