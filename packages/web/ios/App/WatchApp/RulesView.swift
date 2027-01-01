import SwiftUI

/// The rules in short. The website and the iPhone app have them in full
/// (packages/web/src/components/RulesPanel.tsx).
struct RulesView: View {
    private let rules: [(title: String, text: String)] = [
        ("Controls", "Tap a card or turn the Digital Crown to pick it. Tap it again, or use the gold button, to play it. At the top, the number beside the gold card is your base cards, and the next is your points this round."),
        ("Cards", "You and Rajan play Anitha and Deepa. In every suit the order is J, 9, A, 10, K, Q, 8, 7. A Jack is worth 3 points, a 9 is worth 2, an Ace or 10 is worth 1: 28 in all."),
        ("Bidding", "Bid how many points your side will take, from 14. To raise over your partner, bid 20 or more. After all eight cards are dealt, bids start at 24."),
        ("Trump", "The leading bidder sets a card aside. Its suit is the trump, which has no power until someone calls for it."),
        ("Play", "Follow suit if you can. If you cannot, you may call for the trump, and must then play one if you hold one. If nobody calls in seven kai (tricks), the round is void."),
        ("Scoring", "The losing side gives up 1 base card, 2 if the bid was 20 to 23, or 4 if it was 24 or more."),
        ("Kunukku", "Lose your last base card and both partners wear a kunukku, an ear clip. Win a bid of your own to shed it."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(rules, id: \.title) { rule in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rule.title)
                            .font(.system(.headline, design: .serif))
                            .foregroundStyle(Color.goldLight)
                        Text(rule.text).font(.footnote)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
        .navigationTitle("How to play")
        .containerBackground(Color.feltDark.gradient, for: .navigation)
    }
}
