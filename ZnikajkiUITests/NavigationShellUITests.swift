import XCTest

/// Navigation smoke tests (DESIGN §3, D-27) and one full level (SPEC F-04–F-07).
/// All tests launch with `-uiTesting` (Debug only): a test-only progress store wiped at launch and
/// deterministic rounds, in English, so the user's data is never touched.
nonisolated final class NavigationShellUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Finds a placeholder screen by identifier, whatever element type the OS exposes it as.
    @MainActor
    private func screen(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["screen.\(id)"].firstMatch
    }

    /// Taps a button once it exists and is hittable (the push animation may still be running).
    @MainActor
    private func tapWhenReady(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10))
        let hittable = NSPredicate(format: "hittable == true")
        let ready = expectation(for: hittable, evaluatedWith: element)
        wait(for: [ready], timeout: 10)
        element.tap()
    }

    /// iOS 26 can ignore a tap or swipe that lands while a push/pop transition is still animating.
    /// Let the transition settle, act, and retry once if the expected screen didn't appear.
    @MainActor
    private func perform(_ action: () -> Void, expecting id: String, in app: XCUIApplication) {
        let target = screen(id, in: app)
        for _ in 0..<2 {
            Thread.sleep(forTimeInterval: 0.8)
            action()
            if target.waitForExistence(timeout: 5) { return }
        }
        XCTFail("Screen \(id) did not appear")
    }

    @MainActor
    private func launchApp(keepData: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if keepData { app.launchArguments.append("-uiTestingKeepData") }
        app.launch()
        return app
    }

    @MainActor
    private func launchToLevels() -> XCUIApplication {
        let app = launchApp()
        perform({ self.tapWhenReady(app.buttons["open.lands"]) }, expecting: "S-04", in: app)
        perform({ self.tapWhenReady(app.buttons["open.levels.forest"]) }, expecting: "S-05", in: app)
        return app
    }

    /// Edge pan like a finger: starts at the very edge and moves at a moderate speed.
    @MainActor
    private func edgeSwipe(_ app: XCUIApplication, from dx: CGFloat = 0.0, dy: CGFloat = 0.5) {
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: dy))
            .press(forDuration: 0.1,
                   thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: dy)),
                   withVelocity: XCUIGestureVelocity(600),
                   thenHoldForDuration: 0.1)
    }

    @MainActor
    func testBackButtonsWalkTheStack() {
        let app = launchToLevels()
        perform({ self.tapWhenReady(app.buttons["button.back"].firstMatch) }, expecting: "S-04", in: app)
        perform({ self.tapWhenReady(app.buttons["button.back"].firstMatch) }, expecting: "S-03", in: app)
    }

    @MainActor
    func testEdgeSwipeGoesBackOnPushedScreens() {
        let app = launchToLevels()
        perform({ self.edgeSwipe(app) }, expecting: "S-04", in: app)
    }

    @MainActor
    func testGameCoverIgnoresSwipesAndClosesWithBackButton() {
        let app = launchToLevels()
        perform({ self.tapWhenReady(app.buttons["level.1"]) }, expecting: "S-07", in: app)
        let game = screen("S-07", in: app)

        let window = app.windows.firstMatch
        // Edge swipe, swipe across the content (iOS 26 content swipe-back) and swipe down.
        edgeSwipe(app)
        edgeSwipe(app, from: 0.3, dy: 0.85)
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        XCTAssertTrue(game.exists, "The game must not be dismissed by a system gesture")

        perform({ self.tapWhenReady(app.buttons["button.back"].firstMatch) }, expecting: "S-05", in: app)
    }

    /// Plays level 1 to the end: Ready, then options until the right one (wrong taps are allowed),
    /// for every round; the reward appears and level 2 is unlocked (AC-04.2, AC-06.x, AC-07.1).
    @MainActor
    func testPlayingLevelOneUnlocksLevelTwo() {
        let app = launchToLevels()
        playLevelOne(app)

        perform({ self.tapWhenReady(app.buttons["button.levels"]) }, expecting: "S-05", in: app)
        XCTAssertEqual(app.buttons["level.1"].value as? String, "Completed")
        XCTAssertEqual(app.buttons["level.2"].value as? String, "Next to play")

        // Relaunch with the same (test-only) store: the progress must be restored, not reset (AC-11.1).
        app.terminate()
        let relaunched = launchApp(keepData: true)
        perform({ self.tapWhenReady(relaunched.buttons["open.lands"]) }, expecting: "S-04", in: relaunched)
        perform({ self.tapWhenReady(relaunched.buttons["open.levels.forest"]) }, expecting: "S-05", in: relaunched)
        XCTAssertEqual(relaunched.buttons["level.1"].value as? String, "Completed")
        XCTAssertEqual(relaunched.buttons["level.2"].value as? String, "Next to play")
        XCTAssertEqual(relaunched.buttons["level.3"].value as? String, "Locked")
    }

    /// Plays level 1 from S-05 to its reward.
    @MainActor
    private func playLevelOne(_ app: XCUIApplication) {
        XCTAssertEqual(app.buttons["level.2"].value as? String, "Locked")
        perform({ self.tapWhenReady(app.buttons["level.1"]) }, expecting: "S-07", in: app)

        let reward = screen("S-08", in: app)
        let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'option.'"))
        for _ in 0..<6 where !reward.exists {
            let ready = app.buttons["button.ready"]
            if ready.waitForExistence(timeout: 5), ready.isHittable { ready.tap() }
            XCTAssertTrue(options.firstMatch.waitForExistence(timeout: 5))
            // Tap enabled options until none is left enabled: the correct one disables the rest.
            for _ in 0..<5 {
                let enabled = options.allElementsBoundByIndex.filter { $0.isEnabled && $0.isHittable }
                guard let option = enabled.first else { break }
                option.tap()
                Thread.sleep(forTimeInterval: 0.4)
            }
            _ = reward.waitForExistence(timeout: 4)
        }
        XCTAssertTrue(reward.waitForExistence(timeout: 5), "Reward screen did not appear")
        XCTAssertTrue(app.buttons["button.next"].exists)
    }

    /// Leaving the app while memorizing pauses the round; coming back shows S-06 (AC-05.5, DESIGN S-06).
    @MainActor
    func testInterruptionDuringMemorizeShowsPauseOverlay() {
        let app = launchToLevels()
        perform({ self.tapWhenReady(app.buttons["level.1"]) }, expecting: "S-07", in: app)
        XCTAssertTrue(app.buttons["button.ready"].waitForExistence(timeout: 5))

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 1)
        app.activate()

        XCTAssertTrue(screen("S-06", in: app).waitForExistence(timeout: 5))
        tapWhenReady(app.buttons["button.resume"])
        XCTAssertTrue(app.buttons["button.ready"].waitForExistence(timeout: 5))
        XCTAssertFalse(screen("S-06", in: app).exists)

        // Interrupted again: the back button on the pause screen leaves the level (DESIGN S-06).
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 1)
        app.activate()
        XCTAssertTrue(screen("S-06", in: app).waitForExistence(timeout: 5))
        perform({ self.tapWhenReady(self.screen("S-06", in: app).buttons["button.back"]) }, expecting: "S-05", in: app)
    }

    /// The reward's Album button closes the game and opens the album (S-08 → S-09).
    @MainActor
    func testRewardAlbumButtonOpensTheAlbum() {
        let app = launchToLevels()
        playLevelOne(app)
        perform({ self.tapWhenReady(app.buttons["button.album"]) }, expecting: "S-09", in: app)
    }

    // MARK: Slice 2

    /// Walks back to Home from any pushed screen.
    /// The back button of the visible screen; screens lower in the stack keep theirs in the hierarchy.
    @MainActor
    private func visibleBackButton(_ app: XCUIApplication) -> XCUIElement {
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if let button = app.buttons.matching(identifier: "button.back").allElementsBoundByIndex.first(where: { $0.isHittable }) {
                return button
            }
            Thread.sleep(forTimeInterval: 0.3)
        }
        return app.buttons["button.back"].firstMatch
    }

    @MainActor
    private func backToHome(_ app: XCUIApplication) {
        for _ in 0..<4 where !screen("S-03", in: app).isHittable {
            Thread.sleep(forTimeInterval: 0.5)
            visibleBackButton(app).tap()
            _ = screen("S-03", in: app).waitForExistence(timeout: 2)
        }
        XCTAssertTrue(screen("S-03", in: app).waitForExistence(timeout: 5))
    }

    @MainActor
    private func levelValue(_ app: XCUIApplication, _ level: Int) -> String? {
        perform({ self.tapWhenReady(app.buttons["open.lands"]) }, expecting: "S-04", in: app)
        perform({ self.tapWhenReady(app.buttons["open.levels.forest"]) }, expecting: "S-05", in: app)
        let value = app.buttons["level.\(level)"].value as? String
        backToHome(app)
        return value
    }

    /// The earned sticker shows in the album with its NEW mark, opens large, and the mark clears
    /// after the album is left (AC-08.1, AC-08.3, AC-08.4).
    @MainActor
    func testAlbumShowsTheEarnedSticker() {
        let app = launchToLevels()
        playLevelOne(app)
        perform({ self.tapWhenReady(app.buttons["button.album"]) }, expecting: "S-09", in: app)

        let slot = app.buttons["slot.forest.1"]
        XCTAssertTrue(slot.waitForExistence(timeout: 5))
        XCTAssertEqual(slot.label, "Fox under a toadstool, new")
        XCTAssertEqual(app.buttons["slot.forest.2"].label, "Sticker to earn, level 2")

        perform({ self.tapWhenReady(slot) }, expecting: "S-10", in: app)
        XCTAssertTrue(app.staticTexts["Fox under a toadstool"].exists)
        tapWhenReady(app.buttons["button.close"])

        backToHome(app)
        perform({ self.tapWhenReady(app.buttons["open.album"]) }, expecting: "S-09", in: app)
        XCTAssertEqual(app.buttons["slot.forest.1"].label, "Fox under a toadstool")
    }

    /// Reset needs the full hold; releasing early deletes nothing (AC-10.1, AC-10.2).
    @MainActor
    func testResetNeedsTheFullHold() {
        let app = launchToLevels()
        playLevelOne(app)
        perform({ self.tapWhenReady(app.buttons["button.levels"]) }, expecting: "S-05", in: app)
        backToHome(app)

        // Early release: nothing happens.
        perform({ self.tapWhenReady(app.buttons["open.settings"]) }, expecting: "S-11", in: app)
        tapWhenReady(app.buttons["button.reset"])
        let hold = app.buttons["button.holdToDelete"]
        XCTAssertTrue(hold.waitForExistence(timeout: 5))
        hold.press(forDuration: 1.0)
        XCTAssertTrue(hold.exists, "Sheet must stay after an early release")
        tapWhenReady(app.buttons["button.cancelReset"])
        XCTAssertTrue(screen("S-11", in: app).waitForExistence(timeout: 5))
        backToHome(app)
        XCTAssertEqual(levelValue(app, 1), "Completed")

        // Full hold: progress deleted, Home shows the confirmation.
        perform({ self.tapWhenReady(app.buttons["open.settings"]) }, expecting: "S-11", in: app)
        tapWhenReady(app.buttons["button.reset"])
        XCTAssertTrue(hold.waitForExistence(timeout: 5))
        hold.press(forDuration: 3.6)
        XCTAssertTrue(app.staticTexts["Progress deleted"].waitForExistence(timeout: 6))
        XCTAssertFalse(screen("S-11", in: app).exists)
        XCTAssertEqual(levelValue(app, 1), "Next to play")
        XCTAssertEqual(levelValue(app, 2), "Locked")
    }

    /// Both documents open inside the app from local text (SPEC F-10a).
    @MainActor
    func testDocumentsOpenInsideTheApp() {
        let app = launchApp()
        perform({ self.tapWhenReady(app.buttons["open.settings"]) }, expecting: "S-11", in: app)
        perform({ self.tapWhenReady(app.buttons["open.about"]) }, expecting: "S-13", in: app)
        for (document, heading) in [("privacy-policy", "1. Sample section"), ("terms-of-use", "1. Sample section")] {
            perform({ self.tapWhenReady(app.buttons["open.document.\(document)"]) }, expecting: "S-15", in: app)
            XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout: 5))
            perform({ self.tapWhenReady(app.buttons["button.back"].firstMatch) }, expecting: "S-13", in: app)
        }
    }
}
