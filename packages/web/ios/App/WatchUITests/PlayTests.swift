import XCTest

/// Plays a round on the simulated watch by tapping what a player would tap,
/// and keeps a screenshot of each kind of turn.
final class PlayTests: XCTestCase {
    private let app = XCUIApplication()
    private var shots = 0

    override func setUp() {
        continueAfterFailure = false
    }

    private func shoot(_ name: String) {
        shots += 1
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(shots)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func button(_ id: String) -> XCUIElement { app.buttons[id].firstMatch }

    func testPlaysARoundAndResumes() {
        // This deal has the player bid, set a trump aside and call for a trump.
        app.launchArguments = ["-reset", "-fast", "-seed", "17"]
        app.launch()
        XCTAssert(button("new-game").waitForExistence(timeout: 30))
        shoot("home")
        button("new-game").tap()

        var seen = Set<String>()
        let end = Date(timeIntervalSinceNow: 400)
        while !button("next-round").exists {
            XCTAssertLessThan(Date(), end, "The round did not finish")
            // Bid once, then pass; call for the trump whenever possible.
            let choices = ["pass", "set-aside", "call-trump", "play"]
            guard var id = choices.first(where: { button($0).exists }) else { continue }
            if id == "pass" && !seen.contains("bid") { id = "bid" }
            // Both buttons appear together, perhaps just after the look for "call-trump".
            if id == "play" && button("call-trump").exists { id = "call-trump" }
            if seen.insert(id).inserted { shoot(id) }
            if id == "play" && seen.insert("card").inserted {
                playByTappingACard()
            } else {
                button(id).tap()
                if id == "play" && seen.insert("kai").inserted { shoot("kai") }
            }
        }
        XCTAssert(seen.isSuperset(of: ["bid", "set-aside", "call-trump", "play"]), "Only saw \(seen)")
        shoot("round-end")
        button("next-round").tap()

        // The game must survive the app being closed.
        XCTAssert(button("card").waitForExistence(timeout: 10) || button("bid").exists)
        app.terminate()
        app.launchArguments = ["-fast"]
        app.launch()
        XCTAssert(button("resume").waitForExistence(timeout: 30))
        shoot("resume")
        button("resume").tap()
        XCTAssert(app.staticTexts["Round 2"].waitForExistence(timeout: 10) || button("card").exists)
    }

    /// Picks the last usable card by tapping it, then plays it with a second tap.
    private func playByTappingACard() {
        let usable = app.buttons.matching(identifier: "card-usable")
        let card = usable.element(boundBy: usable.count - 1)
        let name = card.label
        if !card.isSelected { card.tap() }
        shoot("picked")
        XCTAssert(button("play").label.contains(name), "Tapping \(name) picked \(button("play").label)")
        card.tap()
        XCTAssert(app.buttons[name].waitForNonExistence(timeout: 5), "\(name) was not played")
    }
}
