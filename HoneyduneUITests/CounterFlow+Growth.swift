import XCTest

extension CounterFlow {
    private func waitForLabel(_ id: String, text: String, seconds: TimeInterval = 10) {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        let expected = expectation(for: predicate, evaluatedWith: app.buttons[id])
        wait(for: [expected], timeout: seconds)
    }

    private func waitForEnabled(_ id: String) {
        let predicate = NSPredicate(format: "enabled == true AND exists == true")
        let expected = expectation(for: predicate, evaluatedWith: app.buttons[id])
        wait(for: [expected], timeout: 8)
    }

    @discardableResult
    func fillOrder(in lane: Int, captureClue: Bool = false) -> Int? {
        let id = "guest.\(lane)"
        var regular: Int?
        waitForEnabled(id)
        let guest = app.buttons[id]
        if guest.label.contains("mystery") {
            let names = ["Safi", "Fig", "Petal", "Basil", "Inky", "Simsim", "Hiba", "Nunu", "Taffy"]
            let favorites = [0, 3, 1, 2, 4, 5, 6, 7, 8]
            guard let i = names.firstIndex(where: { guest.label.hasPrefix($0) }) else {
                XCTFail("No matching customer for \(guest.label)")
                return nil
            }
            regular = i
            let correct = "choice.\(favorites[i])"
            tap(id)
            XCTAssertTrue(app.buttons[correct].waitForExistence(timeout: 6))
            if captureClue {
                capture("A little clue")
                let choices = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'choice.'")).allElementsBoundByIndex
                if let wrong = choices.first(where: { $0.identifier != correct }) {
                    wrong.tap()
                    XCTAssertFalse(wrong.isEnabled)
                }
            }
            tap(correct)
            XCTAssertTrue(guest.waitForExistence(timeout: 7))
        }
        if regular == nil, guest.label.hasSuffix("Needs prep") { tap(id) }
        if !guest.label.hasSuffix("Ready") { waitForLabel(id, text: "Ready") }
        tap(id)
        return regular
    }

    func testShiftToFirstGiftBox() throws {
        start()
        var firstClue: Int?
        for n in 0..<17 {
            if n == 8 {
                XCTAssertTrue(app.buttons["perk.0"].waitForExistence(timeout: 8))
                capture("Closing slip")
                tap("perk.0")
                waitForLabel("today", text: "Day 2")
            }
            let r = fillOrder(in: n % 3, captureClue: firstClue == nil)
            if let r { firstClue = firstClue ?? r }
            let count = n < 8 ? n + 1 : n - 7
            if n != 7 { waitForLabel("today", text: "served \(count) of") }
        }
        tap("tray.4")
        tap("learn")
        tap("tray.5")
        tap("learn")
        XCTAssertTrue(app.buttons["gift.box"].waitForExistence(timeout: 5))
        capture("Gift at counter")
        tap("gift.box")
        XCTAssertTrue(app.buttons["slot.0"].waitForExistence(timeout: 6))
        capture("First gift box")
        tap("hint")
        capture("Box hint")
        tap("slot.0")
        tap("slot.3")
        if app.buttons["prep.box"].waitForExistence(timeout: 1.5) { tap("prep.box") }
        XCTAssertTrue(app.buttons["send.box"].waitForExistence(timeout: 9))
        capture("Packed")
        tap("send.box")
        XCTAssertTrue(app.buttons["done.box"].waitForExistence(timeout: 5))
        capture("First delivery")
        tap("done.box")
        XCTAssertTrue(app.buttons["guest.1"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["gift.box"].exists)
        let guest = try XCTUnwrap(firstClue)
        tap("cookies")
        tap("draw.\(guest)")
        XCTAssertTrue(app.buttons["stencil"].waitForExistence(timeout: 5))
        capture("Cookie request")
        XCTAssertFalse(app.buttons["deliver"].isEnabled)
        tap("stencil")
        XCTAssertTrue(app.buttons["deliver"].isEnabled)
        capture("Matching cookie")
        tap("deliver")
        tap("cookie.done")
        tap("map")
        capture("Expansion")
        tap("dismiss")
    }
}

