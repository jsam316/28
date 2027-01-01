import SwiftUI
import TwentyEightEngine

/// A playing card. The rank and suit sit in the top left corner, where they
/// stay visible when cards overlap.
struct CardView: View {
    let card: Card
    var width: CGFloat = 36
    var dimmed = false
    var outlined = false

    var body: some View {
        RoundedRectangle(cornerRadius: width * 0.14)
            .fill(Color.ivory)
            .overlay(alignment: .topLeading) {
                VStack(spacing: -width * 0.06) {
                    Text(card.rank.rawValue)
                        .font(.system(size: width * 0.44, weight: .bold, design: .serif))
                        .tracking(card.rank == .ten ? -1.5 : 0)
                    Text(card.suit.symbol)
                        .font(.system(size: width * 0.4))
                }
                .fixedSize()
                .frame(width: width * 0.54)
                .padding(.top, width * 0.02)
            }
            .overlay(alignment: .bottomTrailing) {
                Text(card.suit.symbol)
                    .font(.system(size: width * 0.5))
                    .padding(.trailing, width * 0.06)
            }
            .foregroundStyle(card.suit.isRed ? Color.cardRed : .cardBlack)
            .overlay {
                if dimmed { RoundedRectangle(cornerRadius: width * 0.14).fill(.black.opacity(0.55)) }
            }
            .overlay {
                RoundedRectangle(cornerRadius: width * 0.14)
                    .strokeBorder(outlined ? Color.gold : .black.opacity(0.35), lineWidth: outlined ? 2 : 0.5)
            }
            .frame(width: width, height: width * 1.4)
            .accessibilityElement()
            .accessibilityLabel(card.spokenName)
    }
}

extension Card {
    var spokenName: String { "\(rank.name) of \(suit.name)" }
}

/// Leaves the card as it is: the built-in styles turn disabled buttons
/// see-through, which makes overlapping cards unreadable.
private struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle())
    }
}

/// Your cards in a row, overlapping to fit. Tap one to pick it, or turn the
/// Digital Crown; tap the picked card again to use it.
struct HandView: View {
    let cards: [Card]
    /// Cards that can be picked now; nil when it is not your turn to pick.
    let options: [Card]?
    let selected: Card?
    /// The trump you set aside, outlined while it is hidden from the others.
    let setAside: Card?
    let cardWidth: CGFloat
    let tap: (Card) -> Void

    private let lift: CGFloat = 9

    var body: some View {
        GeometryReader { space in
            let gaps = CGFloat(max(cards.count - 1, 1))
            let step = min(cardWidth - 2, (space.size.width - cardWidth) / gaps)
            let start = (space.size.width - cardWidth - step * CGFloat(cards.count - 1)) / 2
            ZStack(alignment: .topLeading) {
                ForEach(Array(cards.enumerated()), id: \.element) { index, card in
                    let usable = options?.contains(card) ?? true
                    Button { tap(card) } label: {
                        CardView(card: card, width: cardWidth, dimmed: !usable, outlined: card == setAside)
                    }
                    .buttonStyle(CardButtonStyle())
                    .disabled(options?.contains(card) != true)
                    .accessibilityIdentifier(options?.contains(card) == true ? "card-usable" : "card")
                    .accessibilityAddTraits(card == selected ? .isSelected : [])
                    .offset(x: start + step * CGFloat(index), y: card == selected ? 0 : lift)
                }
            }
        }
        .frame(height: cardWidth * 1.4 + lift)
        .animation(.snappy(duration: 0.2), value: selected)
        .animation(.snappy(duration: 0.25), value: cards)
    }
}
