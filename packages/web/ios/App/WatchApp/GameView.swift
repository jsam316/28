import SwiftUI
import TwentyEightEngine
import WatchKit

struct GameView: View {
    @Environment(GameModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// What the Digital Crown moves: the picked card, or the bid.
    @State private var crown = 0.0

    var body: some View {
        Group {
            if let state = model.state {
                if state.phase == .roundEnd, model.resting == nil, let result = state.lastResult {
                    RoundEndView(state: state, result: result)
                } else {
                    // The table needs the whole screen, so sizes follow from it.
                    GeometryReader { space in table(state, space.size) }
                        .ignoresSafeArea()
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        .containerBackground(Color.feltDark.gradient, for: .navigation)
        .onAppear { model.resume() }
        .onDisappear { model.pause() }
    }

    private func table(_ state: GameState, _ screen: CGSize) -> some View {
        let options = model.isYourTurn ? cardOptions(state) : []
        let selected = options.isEmpty ? nil : options[min(max(Int(crown.rounded()), 0), options.count - 1)]
        return VStack(spacing: 3) {
            header(state)
                .frame(height: screen.height * 0.15)
            ScoreStrip(state: state)
            Group {
                if let reason = model.redealt, model.resting == nil {
                    Text(reason)
                        .font(.system(size: 14, design: .serif))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7)
                } else if model.isYourTurn && state.phase == .bidding {
                    BiddingView(state: state, value: bidValue(state), change: changeBid(state))
                } else if model.isYourTurn && state.phase == .trumpSelection {
                    TrumpPicker(selected: selected)
                } else {
                    TableView(state: state, selected: selected)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HandView(
                cards: model.hand,
                options: options.isEmpty ? nil : options,
                selected: selected,
                setAside: state.trump.chosenBySeat == GameModel.you && !state.trump.revealed ? state.trump.card : nil,
                cardWidth: screen.width * 0.22
            ) { card in
                if card == selected {
                    use(card, state)
                } else if let index = options.firstIndex(of: card) {
                    crown = Double(index)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, screen.height * 0.03)
        .focusable()
        .digitalCrownRotation(
            $crown, from: 0, through: Double(crownSteps(state, options)), by: 1, sensitivity: .low,
            isContinuous: false, isHapticFeedbackEnabled: true
        )
        // Every turn starts on the first choice.
        .onChange(of: model.isYourTurn) { crown = 0 }
        .onChange(of: state.phase) { crown = 0 }
    }

    /// Sits beside the clock, which the system draws at the top right.
    private func header(_ state: GameState) -> some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 24, height: 24)
                    .background(.white.opacity(0.15), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Leave the table")
            Text(title(state))
                .font(.system(size: 14, weight: .semibold, design: .serif))
                .foregroundStyle(Color.goldLight)
            Spacer()
        }
        .padding(.leading, 12)
    }

    private func title(_ state: GameState) -> String {
        guard let bid = state.bidding.currentBid else { return "Round \(state.roundNumber)" }
        let trump = state.view(for: GameModel.you).trump.suit?.symbol ?? ""
        return "Bid \(bid) \(trump)"
    }

    private func cardOptions(_ state: GameState) -> [Card] {
        switch state.phase {
        case .trumpSelection: return model.hand
        case .playing:
            let legal = state.legalCards(GameModel.you)
            return model.hand.filter(legal.contains)
        default: return []
        }
    }

    private func use(_ card: Card, _ state: GameState) {
        model.act(state.phase == .trumpSelection ? .trump(card) : .play(card))
    }

    private func lowestBid(_ state: GameState) -> Int {
        minNextBid(state.bidding, secondBatchDealt: state.secondBatchDealt, seat: GameModel.you)
    }

    private func bidValue(_ state: GameState) -> Int {
        min(lowestBid(state) + Int(crown.rounded()), state.bidding.maxBid)
    }

    private func changeBid(_ state: GameState) -> (Int) -> Void {
        { crown = min(max(crown.rounded() + Double($0), 0), Double(state.bidding.maxBid - lowestBid(state))) }
    }

    private func crownSteps(_ state: GameState, _ options: [Card]) -> Int {
        let steps = state.phase == .bidding ? state.bidding.maxBid - lowestBid(state) : options.count - 1
        return max(steps, 1)
    }
}

/// Base cards held and points taken this round, for each side.
private struct ScoreStrip: View {
    let state: GameState

    var body: some View {
        HStack {
            side("Us", team: 0, .us)
            Spacer(minLength: 4)
            side("Them", team: 1, .them)
        }
        .font(.system(size: 12, weight: .medium))
        .lineLimit(1)
    }

    private func side(_ name: String, team: Team, _ color: Color) -> some View {
        let points = state.pointsCaptured[team]
        return HStack(spacing: 3) {
            Text(name).foregroundStyle(color)
            Image(systemName: "rectangle.portrait.fill").font(.system(size: 9)).foregroundStyle(Color.gold)
            Text("\(state.baseCards[team])")
            Text("· \(points)").foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(state.baseCards[team]) base cards, \(points) points this round")
    }
}

private struct BiddingView: View {
    @Environment(GameModel.self) private var model
    let state: GameState
    let value: Int
    let change: (Int) -> Void

    var body: some View {
        VStack(spacing: 4) {
            Text(prompt)
                .font(.system(size: 12, design: .serif))
                .foregroundStyle(Color.goldLight)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if lowest <= state.bidding.maxBid {
                HStack {
                    step("minus", -1).disabled(value <= lowest).accessibilityLabel("Lower bid")
                    Text("\(value)")
                        .font(.system(size: 26, weight: .bold, design: .serif))
                        .foregroundStyle(Color.goldLight)
                        .frame(maxWidth: .infinity)
                    step("plus", 1).disabled(value >= state.bidding.maxBid).accessibilityLabel("Higher bid")
                }
            }
            HStack(spacing: 4) {
                if state.canDemandRedeal(GameModel.you) {
                    Button("New deal") { model.act(.redeal) }
                        .buttonStyle(TableButtonStyle(kind: .red))
                        .accessibilityIdentifier("redeal")
                } else {
                    Button("Pass") { model.act(.bid(.pass)) }
                        .buttonStyle(TableButtonStyle(kind: .red))
                        .disabled(mustOpen)
                        .accessibilityIdentifier("pass")
                }
                if lowest <= state.bidding.maxBid {
                    Button("Bid \(value)") { model.act(.bid(.bid(value))) }
                        .buttonStyle(TableButtonStyle())
                        .accessibilityIdentifier("bid")
                }
            }
        }
    }

    private var lowest: Int {
        minNextBid(state.bidding, secondBatchDealt: state.secondBatchDealt, seat: GameModel.you)
    }

    /// The opening bidder may not pass.
    private var mustOpen: Bool { !state.secondBatchDealt && !state.bidding.started }

    private var prompt: String {
        guard let bid = state.bidding.currentBid, let bidder = state.bidding.currentBidderSeat else {
            return "You open the bidding"
        }
        if bidder == GameModel.you { return "Raise your \(bid), or pass to keep it" }
        return "\(state.names[bidder]) holds \(bid)"
    }

    private func step(_ symbol: String, _ amount: Int) -> some View {
        Button { change(amount) } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .frame(width: 40, height: 28)
                .background(Color.felt, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct TrumpPicker: View {
    @Environment(GameModel.self) private var model
    let selected: Card?

    var body: some View {
        VStack(spacing: 6) {
            Text("Pick a card to set the trump")
                .font(.system(size: 13, design: .serif))
                .foregroundStyle(Color.goldLight)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
            if let selected {
                Button("Set aside \(selected.label)") { model.act(.trump(selected)) }
                    .buttonStyle(TableButtonStyle())
                    .accessibilityLabel("Set aside \(selected.spokenName)")
                    .accessibilityIdentifier("set-aside")
            }
        }
    }
}

/// The three other players and the kai in progress. You sit at the bottom, and
/// play goes to your right.
private struct TableView: View {
    @Environment(GameModel.self) private var model
    let state: GameState
    let selected: Card?

    var body: some View {
        GeometryReader { space in
            let size = space.size
            let cardWidth = size.height * 0.31
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.felt.gradient)
                    .strokeBorder(Color.gold.opacity(0.5), lineWidth: 1)
                ForEach(1..<4) { seat in
                    SeatBadge(state: state, seat: seat, active: model.resting == nil && state.currentActor == seat)
                        .position(badgePosition(seat, size, cardWidth))
                }
                ForEach(played, id: \.seat) { play in
                    CardView(card: play.card, width: cardWidth, outlined: model.resting?.winner == play.seat)
                        .position(cardPosition(play.seat, size, cardWidth))
                        .transition(.opacity)
                }
                controls
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(4)
            }
            .animation(.easeOut(duration: 0.2), value: played)
        }
    }

    private var played: [PlayedCard] { model.resting?.cards ?? state.trick.cards }

    @ViewBuilder private var controls: some View {
        if let selected {
            HStack(spacing: 4) {
                if state.canRequestTrumpReveal(GameModel.you) {
                    Button("Call trump") { model.act(.reveal) }
                        .buttonStyle(TableButtonStyle(kind: .green))
                        .accessibilityIdentifier("call-trump")
                }
                Button("Play \(selected.label)") { model.act(.play(selected)) }
                    .buttonStyle(TableButtonStyle())
                    .accessibilityLabel("Play \(selected.spokenName)")
                    .accessibilityIdentifier("play")
            }
        } else if let resting = model.resting {
            // Beside your card, so that all four stay visible.
            pill("\(state.names[resting.winner]) +\(resting.points)")
                .accessibilityLabel(model.status)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if !played.contains(where: { $0.seat == GameModel.you }) {
            pill(model.status)
        }
    }

    private func pill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, design: .serif))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(.black.opacity(0.55), in: Capsule())
    }

    // From left to right: Deepa, her card, Rajan, his card, Anitha's card, Anitha.
    private func badgePosition(_ seat: Seat, _ size: CGSize, _ width: CGFloat) -> CGPoint {
        switch seat {
        case 1: CGPoint(x: size.width - 14, y: size.height * 0.36)
        case 2: CGPoint(x: size.width / 2 - width * 0.5, y: width * 0.7 + 3)
        default: CGPoint(x: 14, y: size.height * 0.36)
        }
    }

    private func cardPosition(_ seat: Seat, _ size: CGSize, _ width: CGFloat) -> CGPoint {
        let middle = size.width / 2
        let sideY = size.height * 0.4
        return switch seat {
        case 0: CGPoint(x: middle, y: size.height - width * 0.7 - 4)
        case 1: CGPoint(x: middle + width * 1.6, y: sideY)
        case 2: CGPoint(x: middle + width * 0.5, y: width * 0.7 + 4)
        default: CGPoint(x: middle - width * 1.55, y: sideY)
        }
    }
}

private struct SeatBadge: View {
    let state: GameState
    let seat: Seat
    let active: Bool

    var body: some View {
        let name = state.names[seat]
        let isBidder = state.bidding.currentBidderSeat == seat
        VStack(spacing: 0) {
            Text(name.prefix(1))
                .font(.system(size: 13, weight: .bold, design: .serif))
                .frame(width: 22, height: 22)
                .background(.black.opacity(0.6), in: Circle())
                .overlay(Circle().strokeBorder(active ? Color.goldLight : .team(of: seat), lineWidth: active ? 2.5 : 1))
            if isBidder {
                Text("Bid")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 3)
                    .background(Color.gold, in: Capsule())
                    .offset(y: -3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(state.hands[seat].count) cards\(isBidder ? ", holds the bid" : "")")
    }
}
