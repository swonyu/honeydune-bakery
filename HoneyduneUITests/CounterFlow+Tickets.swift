import XCTest

extension CounterFlow {
    func testEmptyTicketCanStartPrepThenSellTheRightBatch() {
        start()
        let guest = app.buttons["guest.0"]
        let plate = app.buttons["tray.0"]
        XCTAssertTrue(guest.label.hasSuffix("Ready"))
        tap("guest.0")
        wait(for: [expectation(for: NSPredicate(format: "label ENDSWITH 'Needs prep'"),
                               evaluatedWith: guest)], timeout: 5)
        XCTAssertTrue(guest.label.contains("Croissant"))
        XCTAssertEqual(plate.value as? String, "0 in stock")
        capture("Ready to bake")
        tap("guest.0")
        let mid = guest.label
        XCTAssertTrue(mid.hasSuffix("Preparing") || mid.hasSuffix("Ready"))
        wait(for: [expectation(for: NSPredicate(format: "label ENDSWITH 'Ready'"),
                               evaluatedWith: guest)], timeout: 6)
        XCTAssertEqual(plate.value as? String, "2 in stock")
        XCTAssertEqual(app.descendants(matching: .any)["wallet"].label, "33 coins")
        tap("guest.0")
        XCTAssertEqual(plate.value as? String, "1 in stock")
        XCTAssertEqual(app.descendants(matching: .any)["wallet"].label, "41 coins")
        XCTAssertTrue(app.buttons["today"].label.contains("served 2 of 8"))
    }
}
