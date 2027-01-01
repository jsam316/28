import SwiftUI
import TwentyEightEngine

struct RoundEndView: View {
    @Environment(GameModel.self) private var model
    let state: GameState
    let result: RoundResult

    var body: some View {
        let won = result.roundWinnerTeam == 0
        ScrollView {
            VStack(spacing: 6) {
                Text(won ? "You win the round" : "You lose the round")
                    .font(.system(size: 18, weight: .bold, design: .serif))
                    .foregroundStyle(won ? Color.goldLight : .them)
                    .multilineTextAlignment(.center)
                Text(summary)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                HStack {
                    side("Us", 0, .us)
                    side("Them", 1, .them)
                }
                ForEach(notes, id: \.self) { note in
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Button("Next round") { model.nextRound() }
                    .buttonStyle(TableButtonStyle())
                    .accessibilityIdentifier("next-round")
                    .padding(.top, 4)
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Round \(result.roundNumber)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func side(_ name: String, _ team: Team, _ color: Color) -> some View {
        VStack(spacing: 0) {
            Text(name).font(.footnote).foregroundStyle(color)
            Text("\(result.baseCardsAfter[team])").font(.system(size: 24, weight: .bold, design: .serif))
            Text("base cards").font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(.black.opacity(0.3), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private var summary: String {
        let side = result.biddingTeam == 0 ? "We" : "They"
        let points = result.pointsCaptured[result.biddingTeam]
        return "\(side) bid \(result.bid) and took \(points)."
            + (result.fullKai ? " A full kai!" : "")
    }

    private var notes: [String] {
        var notes: [String] = []
        if result.cardsTransferred > 0 {
            let count = result.cardsTransferred
            notes.append(
                "\(result.roundWinnerTeam == 0 ? "We" : "They") take \(count) base \(count == 1 ? "card" : "cards").")
        }
        if let broken = result.brokenTeam {
            notes.append("\(broken == 0 ? "We are" : "They are") broken. The base cards are shared out again.")
        }
        notes += result.kunukkuMarked.map { model.who($0, "wear", "wears") + " a kunukku." }
        notes += result.kunukkuDoubled.map { model.who($0, "take", "takes") + " a second kunukku." }
        notes += result.kunukkuCleared.map { model.who($0, "shed", "sheds") + " a kunukku." }
        return notes
    }
}
