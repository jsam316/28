import SwiftUI

@main
struct WatchApp: App {
    @State private var model = GameModel()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(model)
        }
    }
}
