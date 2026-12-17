import XCTest

@MainActor
final class CounterFlow: XCTestCase {
    let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    func start(fresh: Bool = true, large: Bool = false) {
        app.launchArguments = ["-quiet", "-uitest"]
        if fresh { app.launchArguments += ["-fresh"] }
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launch()
        XCTAssertTrue(app.buttons["guest.0"].waitForExistence(timeout: 20))
    }

    func tap(_ id: String) {
        let control = app.buttons[id]
        XCTAssertTrue(control.waitForExistence(timeout: 5), "Missing \(id)")
        XCTAssertTrue(control.isEnabled, "Disabled \(id)")
        if !control.isHittable {
            for _ in 0..<6 where !control.isHittable {
                if control.frame.midY < app.frame.midY { app.swipeDown() } else { app.swipeUp() }
            }
        }
        XCTAssertTrue(control.isHittable, "Can’t reach \(id)")
        control.tap()
    }

    func capture(_ name: String) {
        Thread.sleep(forTimeInterval: 0.55)
        let snapshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        snapshot.name = name
        snapshot.lifetime = .keepAlways
        add(snapshot)
    }

    func testPipingSavesDraftAndShopSign() {
        start()
        tap("cookies")
        capture("Cookie tin")
        tap("draw.sign")
        let surface = app.descendants(matching: .any)["cookie"]
        XCTAssertTrue(surface.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["deliver"].isEnabled)
        capture("Blank cookie")
        let first = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.33, dy: 0.42))
        let last = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.66, dy: 0.63))
        first.press(forDuration: 0.12, thenDragTo: last)
        XCTAssertTrue(app.buttons["deliver"].isEnabled)
        XCTAssertTrue((surface.value as? String ?? "").hasPrefix("1 stroke."))
        tap("clear")
        XCTAssertFalse(app.buttons["deliver"].isEnabled)
        tap("undo")
        XCTAssertTrue(app.buttons["deliver"].isEnabled)
        tap("clear")
        tap("stencil")
        tap("pattern.8")
        tap("icing.0")
        surface.coordinate(withNormalizedOffset: CGVector(dx: 0.455, dy: 0.481)).tap()
        surface.coordinate(withNormalizedOffset: CGVector(dx: 0.547, dy: 0.481)).tap()
        capture("Star cookie")
        XCTAssertTrue((surface.value as? String ?? "").hasPrefix("3 strokes"))
        app.terminate()
        start(fresh: false)
        tap("cookies")
        tap("draw.sign")
        XCTAssertTrue(surface.waitForExistence(timeout: 4))
        XCTAssertTrue((surface.value as? String ?? "").hasPrefix("3 strokes"))
        XCTAssertTrue((surface.value as? String ?? "").contains("Vanilla icing"))
        tap("deliver")
        capture("Sign installed")
        tap("cookie.done")
        XCTAssertTrue(app.buttons["guest.1"].waitForExistence(timeout: 5))
        capture("Personal sign")
        app.terminate()
        start(fresh: false)
        tap("cookies")
        XCTAssertTrue(app.buttons["draw.sign"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["draw.sign"].label, "Edit my cookie")
    }

    func testFirstOrderRefillAndReturn() {
        start()
        capture("Counter")
        XCTAssertFalse(app.buttons["guest.0"].isSelected)
        XCTAssertEqual(app.buttons["tray.0"].value as? String, "1 in stock")
        tap("guest.0")
        XCTAssertTrue(app.buttons["today"].label.contains("served 1 of 8"))
        XCTAssertEqual(app.buttons["tray.0"].value as? String, "0 in stock")
        XCTAssertTrue(app.descendants(matching: .any)["wallet"].label.contains("33 coins"))
        tap("tray.0")
        capture("First batch")
        let refill = expectation(for: NSPredicate(format: "value == %@", "2 in stock"), evaluatedWith: app.buttons["tray.0"])
        wait(for: [refill], timeout: 6)
        tap("guest.1")
        tap("guest.2")
        tap("tray.4")
        capture("Recipe")
        tap("learn")
        XCTAssertEqual(app.buttons["tray.4"].value as? String, "2 in stock")
        XCTAssertEqual(app.descendants(matching: .any)["wallet"].label, "2 coins")
        app.terminate()
        start(fresh: false)
        XCTAssertTrue(app.buttons["today"].label.contains("served 3 of 8"))
        XCTAssertEqual(app.buttons["tray.4"].value as? String, "2 in stock")
        tap("shop")
        capture("Upgrades")
        tap("section.1")
        capture("Team")
        tap("section.2")
        capture("Decor")
        tap("dismiss")
        tap("journal")
        capture("Journal")
        tap("dismiss")
        tap("settings")
        capture("Settings")
        tap("section.1")
        capture("Arabic settings")
        tap("dismiss")
        capture("Arabic counter")
        XCTAssertTrue(app.buttons["today"].label.contains("النخيل"))
        app.terminate()
        start(fresh: false)
        XCTAssertTrue(app.buttons["today"].label.contains("النخيل"))
    }
}
