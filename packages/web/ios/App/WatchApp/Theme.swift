import SwiftUI
import TwentyEightEngine

// The website's colours (packages/web/src/index.css and theme.css).
extension Color {
    static let gold = Color(red: 0.83, green: 0.69, blue: 0.22)
    static let goldLight = Color(red: 0.95, green: 0.85, blue: 0.53)
    static let ivory = Color(red: 0.99, green: 0.97, blue: 0.93)
    static let cardRed = Color(red: 0.72, green: 0.11, blue: 0.16)
    static let cardBlack = Color(red: 0.1, green: 0.1, blue: 0.12)
    static let us = Color(red: 0.44, green: 0.83, blue: 0.74)
    static let them = Color(red: 0.95, green: 0.66, blue: 0.7)
    static let felt = Color(red: 0.04, green: 0.42, blue: 0.26)
    static let feltDark = Color(red: 0.02, green: 0.2, blue: 0.13)

    static func team(of seat: Seat) -> Color { teamOf(seat) == teamOf(GameModel.you) ? .us : .them }
}

/// A capsule button, compact enough to sit on the table.
struct TableButtonStyle: ButtonStyle {
    enum Kind { case gold, green, red }
    var kind = Kind.gold
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 28)
            .foregroundStyle(kind == .gold ? Color.black : .white)
            .background(background, in: Capsule())
            .opacity(!isEnabled ? 0.35 : configuration.isPressed ? 0.7 : 1)
    }

    private var background: Color {
        switch kind {
        case .gold: .gold
        case .green: Color(red: 0.1, green: 0.33, blue: 0.24)
        case .red: Color(red: 0.5, green: 0.15, blue: 0.17)
        }
    }
}
