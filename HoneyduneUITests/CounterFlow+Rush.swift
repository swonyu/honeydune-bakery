import XCTest

extension CounterFlow {
    private func launchIsland(fresh: Bool) {
        app.launchArguments = ["-quiet", "-uitest", "-home"]
        if fresh {app.launchArguments.append("-fresh")}
        app.launch()
        XCTAssertTrue(app.buttons["rush.play"].waitForExistence(timeout: 22))
    }

    func testServeSaveAndResumeASoloShift() {
        launchIsland(fresh: true)
        tap("rush.play")
        tap("kitchen.start")
        tap("station.21")
        tap("station.27")
        tap("station.3")
        let served = app.descendants(matching: .any)["rush.served"].firstMatch
        let predicate = NSPredicate(format: "value == %@", "1")
        let wait = XCTNSPredicateExpectation(predicate: predicate, object: served)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 14), .completed)
        tap("rush.switch")
        let chef = app.descendants(matching: .any)["rush.hand"].firstMatch
        XCTAssertTrue(chef.label.contains("Inky"))
        tap("rush.pause")
        capture("Solo break")
        tap("pause.save")
        XCTAssertTrue(app.buttons["rush.play"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["rush.play"].label, "Resume solo")
        app.terminate()
        launchIsland(fresh: false)
        tap("rush.play")
        XCTAssertTrue(app.staticTexts["Welcome back"].waitForExistence(timeout: 5))
        capture("Reopened shift")
        tap("pause.resume")
        XCTAssertTrue(chef.waitForExistence(timeout: 5))
        XCTAssertTrue(chef.label.contains("Inky"))
        XCTAssertEqual(served.value as? String, "1")
        tap("rush.pause")
        tap("pause.leave")
        app.alerts.buttons["Leave"].tap()
        XCTAssertTrue(app.buttons["rush.play"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.buttons["rush.play"].label, "Resume solo")
        tap("home.bakery")
        XCTAssertTrue(app.buttons["guest.0"].waitForExistence(timeout: 6))
    }

    func testGuidedPracticeLeavesScoresAndTimelineAlone() {
        launchIsland(fresh: true)
        tap("rush.play")
        tap("kitchen.practice")
        tap("rush.hint")
        tap("station.27")
        tap("station.3")
        let tally = app.descendants(matching: .any)["rush.served"].firstMatch
        let served = NSPredicate(format: "value == %@", "1")
        let wait = XCTNSPredicateExpectation(predicate: served, object: tally)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 14), .completed)
        tap("rush.pause")
        XCTAssertFalse(app.buttons["pause.save"].exists)
        tap("pause.recipes")
        tap("kitchen.close")
        tap("pause.restart")
        XCTAssertTrue(app.staticTexts["result.title"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["result.double"].exists)
        tap("result.home")
        tap("rush.play")
        tap("kitchen.map")
        XCTAssertTrue(app.buttons["level.1"].isEnabled)
        XCTAssertFalse(app.buttons["level.2"].isEnabled)
    }

    func testPrivateRoomValidatesBeforeAnyConnectionAndCanReturnToSolo() throws {
        #if !HONEYDUNE_APP_STORE
        launchIsland(fresh: true)
        tap("home.online")
        let input = app.secureTextFields["online.link"]
        #if HONEYDUNE_GAME_CENTER
        if !input.waitForExistence(timeout: 1) {app.staticTexts["Private playtest room"].tap()}
        #endif
        XCTAssertTrue(input.waitForExistence(timeout: 4))
        tap("online.join")
        XCTAssertTrue(app.staticTexts["online.error"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["online.cancel"].exists)
        tap("online.solo")
        XCTAssertTrue(app.buttons["kitchen.start"].waitForExistence(timeout: 6))
        tap("kitchen.home")
        XCTAssertTrue(app.buttons["home.bakery"].waitForExistence(timeout: 5))
        #endif
    }
}
