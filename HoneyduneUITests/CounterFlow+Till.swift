import XCTest

extension CounterFlow {
    func testLastSaleSurvivesRestartAndReceiptsNeverChangeTheBalance() {
        start()
        tap("wallet")
        XCTAssertTrue(app.staticTexts["Your next sale prints a receipt here."].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["till.older"].exists)
        tap("dismiss")
        tap("guest.0")
        tap("guest.1")
        app.terminate()
        start(fresh: false)
        XCTAssertEqual(app.buttons["wallet"].label, "47 coins")
        tap("wallet")
        let slip = app.descendants(matching: .any)["till.paid"]
        XCTAssertTrue(slip.waitForExistence(timeout: 6))
        XCTAssertEqual(slip.label, "14 coins")
        XCTAssertFalse(app.buttons["till.newer"].isEnabled)
        capture("Paid at the counter")
        tap("till.older")
        XCTAssertTrue(app.staticTexts["Croissant"].waitForExistence(timeout: 5))
        XCTAssertEqual(slip.label, "8 coins")
        XCTAssertFalse(app.buttons["till.older"].isEnabled)
        tap("till.newer")
        XCTAssertTrue(app.staticTexts["Karak"].waitForExistence(timeout: 5))
        XCTAssertEqual(slip.label, "14 coins")
        tap("dismiss")
        XCTAssertTrue(app.buttons["guest.0"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["wallet"].label, "47 coins")
        XCTAssertTrue(app.buttons["today"].label.contains("served 2 of 8"))
    }
}
