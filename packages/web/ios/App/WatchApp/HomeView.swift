import SwiftUI
import TwentyEightEngine

struct HomeView: View {
    private enum Screen { case game, rules }

    @Environment(GameModel.self) private var model
    @AppStorage("28.watchDifficulty") private var difficulty = BotDifficulty.regular
    @AppStorage("28.watchBaseCards") private var baseCards = 6
    @State private var path: [Screen] = []
    @State private var confirmingNewGame = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let state = model.state {
                    Button { path = [.game] } label: {
                        VStack(alignment: .leading) {
                            Text("Resume").font(.headline).foregroundStyle(Color.goldLight)
                            Text("Round \(state.roundNumber) · base cards \(state.baseCards[0])–\(state.baseCards[1])")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("resume")
                }
                Button {
                    if model.state == nil { start() } else { confirmingNewGame = true }
                } label: {
                    Text("New game").font(.headline)
                }
                .accessibilityIdentifier("new-game")
                Picker("Bots", selection: $difficulty) {
                    ForEach(BotDifficulty.allCases, id: \.self) { Text($0.rawValue.capitalized) }
                }
                Picker("Base cards", selection: $baseCards) {
                    ForEach([3, 6, 9], id: \.self) { Text("\($0) each") }
                }
                Button("How to play") { path = [.rules] }
            }
            .navigationTitle("Kunukku 28")
            .navigationBarTitleDisplayMode(.inline)
            .containerBackground(Color.feltDark.gradient, for: .navigation)
            .navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .game: GameView()
                case .rules: RulesView()
                }
            }
            .confirmationDialog("Start a new game?", isPresented: $confirmingNewGame, titleVisibility: .visible) {
                Button("New game", role: .destructive) { start() }
            } message: {
                Text("The game in progress will be lost.")
            }
        }
        .tint(.gold)
    }

    private func start() {
        model.newGame(difficulty: difficulty, baseCards: baseCards)
        path = [.game]
    }
}
