import Capacitor
import GameKit

// Game Center for the game's pages (src/native/gameCenter.ts). A player who is
// already signed in on the phone is recognised quietly at launch. Anyone else
// is asked to sign in only when they press the Game Center button.
@objc(GameCenterPlugin)
public class GameCenterPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "GameCenterPlugin"
    public let jsName = "GameCenter"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "report", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "open", returnType: CAPPluginReturnPromise)
    ]

    private var signInScreen: UIViewController?

    override public func load() {
        DispatchQueue.main.async {
            GKLocalPlayer.local.authenticateHandler = { [weak self] screen, _ in
                self?.signInScreen = screen
                if GKLocalPlayer.local.isAuthenticated {
                    self?.notifyListeners("signedIn", data: [:], retainUntilConsumed: true)
                }
            }
        }
    }

    // Takes the player's totals so far: { scores: [{ id, value }], achievements: [{ id, percent }] }.
    @objc func report(_ call: CAPPluginCall) {
        let scores = (call.getArray("scores") ?? []).compactMap { item -> (String, Int)? in
            guard let item = item as? JSObject, let id = item["id"] as? String,
                  let value = item["value"] as? NSNumber else { return nil }
            return (id, value.intValue)
        }
        let progress = (call.getArray("achievements") ?? []).compactMap { item -> (String, Double)? in
            guard let item = item as? JSObject, let id = item["id"] as? String,
                  let percent = item["percent"] as? NSNumber else { return nil }
            return (id, percent.doubleValue)
        }

        Task { @MainActor in
            guard GKLocalPlayer.local.isAuthenticated else {
                call.resolve(["sent": false])
                return
            }
            do {
                for (id, value) in scores {
                    try await GKLeaderboard.submitScore(
                        value, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [id])
                }
                // Only what moved forward, so a finished achievement is not announced twice.
                let known = Dictionary(
                    try await GKAchievement.loadAchievements().map { ($0.identifier, $0.percentComplete) },
                    uniquingKeysWith: max)
                let news = progress.filter { $0.1 > (known[$0.0] ?? 0) }.map { id, percent in
                    let achievement = GKAchievement(identifier: id)
                    achievement.percentComplete = percent
                    achievement.showsCompletionBanner = true
                    return achievement
                }
                if !news.isEmpty {
                    try await GKAchievement.report(news)
                }
                call.resolve(["sent": true])
            } catch {
                call.reject(error.localizedDescription)
            }
        }
    }

    @objc func open(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            if GKLocalPlayer.local.isAuthenticated {
                GKAccessPoint.shared.trigger(state: .dashboard) {}
                call.resolve(["opened": true])
            } else if let screen = self.signInScreen, let page = self.bridge?.viewController {
                page.present(screen, animated: true)
                call.resolve(["opened": true])
            } else {
                call.resolve(["opened": false])
            }
        }
    }
}
