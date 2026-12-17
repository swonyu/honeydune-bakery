import XCTest

extension CounterFlow {
    func testOpeningCounterAccessibility() throws {
        start()
        for name in ["guest.0", "guest.1", "guest.2", "today", "guide", "settings", "shop", "cookies", "map", "journal"]
            + (0...5).map({ "tray.\($0)" }) {
            let button = app.buttons[name]
            XCTAssertTrue(button.isHittable, name)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, name)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, name)
            XCTAssertFalse(button.label.isEmpty, name)
            XCTAssertFalse(button.isSelected, name)
        }
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .textClipped, .contrast, .trait])
    }

    func testMapAndRightToLeft() {
        start()
        tap("map")
        tap("pin.1")
        capture("Island")
        tap("pin.4")
        capture("Last stop")
        tap("previous.stop")
        tap("next.stop")
        tap("pin.0")
        capture("Palm Square")
        tap("dismiss")
        tap("settings")
        tap("section.1")
        tap("dismiss")
        tap("map")
        tap("pin.1")
        capture("Arabic island")
        tap("map.recipe")
        capture("Arabic recipe")
        tap("dismiss")
        tap("cookies")
        tap("draw.sign")
        capture("Arabic icing")
    }

    func testMaximumTextSizeCanServeAndOpenSettings() {
        start(large: true)
        capture("Largest type")
        let jump = app.buttons["jump"]
        XCTAssertTrue(jump.waitForExistence(timeout: 6))
        jump.tap()
        app.buttons["Guests"].tap()
        capture("Guests in a column")
        tap("guest.0")
        XCTAssertTrue(app.buttons["today"].label.contains("served 1 of 8"))
        app.swipeDown()
        tap("settings")
        capture("Large settings")
        tap("section.1")
        capture("Large Arabic settings")
        tap("dismiss")
        XCTAssertTrue(app.buttons["today"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["today"].label.contains("النخيل"))
        capture("Very large Arabic")
    }

    func testRelaxedTiming() {
        start()
        tap("settings")
        let setting = app.switches["relaxed.timing"]
        XCTAssertTrue(setting.waitForExistence(timeout: 4))
        if !setting.isHittable { app.swipeUp() }
        setting.tap()
        tap("dismiss")
        tap("tray.2")
        tap("tray.2")
        XCTAssertEqual(app.descendants(matching: .any)["wallet"].label, "29 coins")
        XCTAssertEqual(app.buttons["tray.2"].value as? String, "3 in stock")
    }
}

