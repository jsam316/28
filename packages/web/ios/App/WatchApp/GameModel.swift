import SwiftUI
import TwentyEightEngine
import WatchKit

/// One solo game: you in seat 0 against three bots. It is saved after every
/// move, so leaving the app or a restart loses nothing.
@MainActor @Observable
final class GameModel {
    nonisolated static let you: Seat = 0
    private static let saveKey = "28.watchGame"

    private struct Save: Codable {
        var version = 1
        var difficulty: BotDifficulty
        var state: GameState
    }

    /// A finished kai left on the table for a moment so it can be seen.
    struct Resting: Equatable {
        let cards: [PlayedCard]
        let winner: Seat
        let points: Int
    }

    private(set) var state: GameState?
    private(set) var resting: Resting?
    private(set) var status = ""
    /// Why the cards were just dealt again, while it is being shown.
    private(set) var redealt: String?
    private var difficulty = BotDifficulty.regular
    private var turn: Task<Void, Never>?
    private var random = secureRandom
    private var speed = 1.0

    init() {
        #if DEBUG
        readTestOptions()
        #endif
        if let data = UserDefaults.standard.data(forKey: Self.saveKey),
            let save = try? JSONDecoder().decode(Save.self, from: data), save.version == 1
        {
            state = save.state
            difficulty = save.difficulty
        }
    }

    var isYourTurn: Bool {
        resting == nil && redealt == nil && state?.currentActor == Self.you
    }

    /// Your cards, grouped by suit in alternating colours, strongest first.
    var hand: [Card] {
        let order: [Suit] = [.spades, .hearts, .clubs, .diamonds]
        return (state?.hands[Self.you] ?? []).sorted {
            ($0.suit == $1.suit)
                ? $0.strength > $1.strength
                : order.firstIndex(of: $0.suit)! < order.firstIndex(of: $1.suit)!
        }
    }

    // MARK: Playing

    func newGame(difficulty: BotDifficulty, baseCards: Int) {
        self.difficulty = difficulty
        resting = nil
        redealt = nil
        state = .new(names: ["You", "Anitha", "Rajan", "Deepa"], baseCardsPerTeam: baseCards, random: random)
        status = "Cards dealt"
        saveAndContinue()
    }

    func nextRound() {
        guard var next = state, (try? next.startNextRound(random: random)) != nil else { return }
        state = next
        status = "Cards dealt"
        saveAndContinue()
    }

    func act(_ action: BotAction) {
        guard isYourTurn else { return }
        perform(action, by: Self.you)
    }

    /// Stops the bots while the table is off screen.
    func pause() {
        turn?.cancel()
    }

    func resume() {
        continuePlay()
    }

    private func perform(_ action: BotAction, by seat: Seat) {
        guard let before = state else { return }
        var after = before
        do {
            try after.apply(action, by: seat, random: random)
        } catch {
            // Only legal moves are offered, so this is a mistake in the app.
            assertionFailure("\(error)")
            return
        }
        state = after
        status = describe(action, by: seat, after)

        if case .play(let card) = action, before.trick.cards.count == 3 {
            let cards =
                before.trick.cards
                + [PlayedCard(seat: seat, card: card, playedAfterReveal: after.trump.revealed)]
            // A void round clears the table, and then no trump was ever shown.
            let winner = after.completedTricks.last?.winnerSeat ?? winningPlay(cards, trumpSuit: nil).seat
            let points = cards.reduce(0) { $0 + $1.card.points }
            resting = Resting(cards: cards, winner: winner, points: points)
            status = "\(who(winner, "win", "wins")) \(points) \(points == 1 ? "point" : "points")"
        }
        if after.phase == .bidding && !after.bidding.started {
            redealt =
                switch (action, before.phase) {
                case (.redeal, _): "\(who(seat, "have", "has")) no point cards. The hand is dealt again."
                case (_, .playing): "Nobody called for the trump, so the round is void and dealt again."
                default: "One hand holds all four Jacks. The cards are dealt again."
                }
        }
        saveAndContinue()
    }

    private func saveAndContinue() {
        if let state, let data = try? JSONEncoder().encode(Save(difficulty: difficulty, state: state)) {
            UserDefaults.standard.set(data, forKey: Self.saveKey)
        }
        continuePlay()
    }

    /// Clears the table after a pause, then lets the next bot move.
    private func continuePlay() {
        turn?.cancel()
        turn = Task {
            if resting != nil {
                guard await wait(1.6) else { return }
                resting = nil
            }
            if redealt != nil {
                guard await wait(3) else { return }
                redealt = nil
            }
            guard let state else { return }
            if let result = state.lastResult, state.phase == .roundEnd {
                play(result.roundWinnerTeam == teamOf(Self.you) ? .success : .failure)
                return
            }
            guard let seat = state.currentActor else { return }
            if seat == Self.you {
                play(.click)
                return
            }
            guard await wait(0.8) else { return }
            let view = state.view(for: seat)
            let action = await Task.detached { [difficulty, random] in
                decideBotAction(view, difficulty, random: random)
            }.value
            guard !Task.isCancelled, let action else { return }
            perform(action, by: seat)
        }
    }

    /// False if the wait was cut short because something else happened.
    private func wait(_ seconds: Double) async -> Bool {
        (try? await Task.sleep(for: .seconds(seconds * speed))) != nil
    }

    private func play(_ haptic: WKHapticType) {
        WKInterfaceDevice.current().play(haptic)
    }

    // MARK: Words

    func who(_ seat: Seat, _ yours: String, _ theirs: String) -> String {
        seat == Self.you ? "You \(yours)" : "\(state?.names[seat] ?? "") \(theirs)"
    }

    private func describe(_ action: BotAction, by seat: Seat, _ after: GameState) -> String {
        switch action {
        case .bid(.pass): who(seat, "pass", "passes")
        case .bid(.bid(let value)): who(seat, "bid", "bids") + " \(value)"
        case .redeal: who(seat, "ask", "asks") + " for a new deal"
        case .trump: who(seat, "set", "sets") + " a trump aside"
        case .reveal: "Trump is \(after.trump.suit?.name ?? "")"
        case .play(let card): who(seat, "play", "plays") + " \(card.label)"
        }
    }

    // MARK: Tests

    #if DEBUG
    /// The simulator test asks for a known deal and for bots that do not dawdle.
    private func readTestOptions() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-reset") { UserDefaults.standard.removeObject(forKey: Self.saveKey) }
        if arguments.contains("-fast") { speed = 0.25 }
        if let index = arguments.firstIndex(of: "-seed"), arguments.indices.contains(index + 1),
            let seed = UInt32(arguments[index + 1])
        {
            random = seededRandom(seed)
        }
    }
    #endif
}
