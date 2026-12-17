import XCTest

extension CounterFlow {
    func testTrayToGuestRequiresAMatchAndWorksInBothDirections() {
        start()
        let basket = app.buttons["tray.0"], fox = app.buttons["guest.0"], fig = app.buttons["guest.1"]
        let wallet = app.descendants(matching: .any)["wallet"]
        basket.press(forDuration: 0.21, thenDragTo: fig)
        XCTAssertEqual(basket.value as? String, "1 in stock")
        XCTAssertEqual(wallet.label, "25 coins")
        XCTAssertTrue(app.buttons["today"].label.contains("served 0 of 8"))
        capture("Wrong guest")
        basket.press(forDuration: 0.18, thenDragTo: fox)
        XCTAssertEqual(wallet.label, "33 coins")
        XCTAssertTrue(app.buttons["today"].label.contains("served 1 of 8"))
        XCTAssertEqual(basket.value as? String, "0 in stock")
        XCTAssertTrue(fox.wait(for: \.isEnabled, toEqual: true, timeout: 4))
        basket.press(forDuration: 0.18, thenDragTo: fox)
        XCTAssertEqual(wallet.label, "33 coins")
        XCTAssertTrue(app.buttons["today"].label.contains("served 1 of 8"))
        XCTAssertEqual(basket.value as? String, "0 in stock, preparing more")
        tap("settings")
        tap("section.1")
        tap("dismiss")
        XCTAssertTrue(fig.waitForExistence(timeout: 6))
        app.buttons["tray.3"].press(forDuration: 0.21, thenDragTo: fig)
        XCTAssertEqual(wallet.label.compactMap(\.wholeNumberValue), [4,7])
        tap("settings")
        tap("section.0")
        tap("dismiss")
        XCTAssertEqual(wallet.label, "47 coins")
        XCTAssertEqual(basket.value as? String, "2 in stock")
        tap("tray.2")
        XCTAssertEqual(app.buttons["tray.2"].value as? String, "1 in stock, preparing more")
        tap("guest.0")
        XCTAssertEqual(wallet.label, "55 coins")
    }
}

