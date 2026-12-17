import XCTest

extension CounterFlow {
    func testRecipeCardGuidesFirstPurchaseAndKeepsTheMenuOpen() {
        start()
        tap("tray.5")
        tap("recipe.tart")
        let learn = app.buttons["learn"]
        XCTAssertTrue(learn.waitForExistence(timeout: 5))
        XCTAssertFalse(learn.isEnabled)
        tap("dismiss")

        for seat in 0..<3 { tap("guest.\(seat)") }
        tap("journal")
        tap("section.1")
        tap("recipe.row.4")
        let facts = app.descendants(matching: .any)["recipe.facts"]
        XCTAssertTrue(facts.waitForExistence(timeout: 5))
        XCTAssertTrue(facts.label.contains("18 coins"))
        XCTAssertTrue(facts.label.contains("2 in 4.6"))
        tap("learn")
        XCTAssertEqual(app.descendants(matching: .any)["wallet"].label, "2 coins")
        XCTAssertEqual(app.buttons["tray.4"].value as? String, "2 in stock")

        tap("journal")
        tap("section.1")
        tap("recipe.row.9")
        XCTAssertTrue(app.buttons["recipe.map"].waitForExistence(timeout: 5))
        tap("recipe.all")
        tap("recipe.row.0")
        tap("recipe.counter")
        XCTAssertEqual(app.descendants(matching: .any)["wallet"].label, "2 coins")
        XCTAssertTrue(app.buttons["today"].label.contains("served 3 of 8"))
    }

    func testFollowSpecialtyToItsShopAndBackToNextGoal() {
        start()
        tap("journal")
        tap("section.1")
        tap("recipe.row.9")
        tap("recipe.map")
        XCTAssertTrue(app.buttons["pin.4"].waitForExistence(timeout: 5))
        for index in stride(from: 4, through: 2, by: -1) {
            XCTAssertTrue(app.buttons["pin.\(index)"].isSelected)
            tap("map.prerequisite")
        }
        XCTAssertTrue(app.buttons["pin.1"].isSelected)
        XCTAssertFalse(app.buttons["open.1"].isEnabled)
        tap("map.recipe")
        XCTAssertTrue(app.buttons["learn"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["learn"].isEnabled)
        tap("dismiss")
        XCTAssertEqual(app.descendants(matching: .any)["wallet"].label, "25 coins")
    }
}
