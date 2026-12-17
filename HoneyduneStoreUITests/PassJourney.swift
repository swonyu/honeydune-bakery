#if DEBUG && targetEnvironment(simulator)
import XCTest
import StoreKit
import StoreKitTest

@MainActor
final class PassJourney: XCTestCase {
    let app = XCUIApplication()
    private let offer = "com.honeydune.bakery.removeads"

    private func openCatalog() async throws -> SKTestSession {
        continueAfterFailure = false
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource:"Honeydune", withExtension:"storekit"))
        let test = try SKTestSession(contentsOf:file)
        test.resetToDefaultState()
        test.disableDialogs = true
        test.storefront = "USA"
        test.locale = Locale(identifier:"en_US")
        test.clearTransactions()
        launch()
        press("store.fromHome")
        guard app.buttons["store.buy"].waitForExistence(timeout:12),
              app.buttons["store.buy"].label.contains("$1.99") else {
            throw LocalStoreError.wrongCatalog("The simulator did not load the Xcode test catalog")
        }
        let probe = try await test.buyProduct(identifier:"test.honeydune.catalog.D76FCB50")
        guard probe.environment == .xcode, probe.appBundleID == "com.honeydune.bakery" else {
            throw LocalStoreError.wrongCatalog(probe.appBundleID)
        }
        test.clearTransactions()
        addTeardownBlock {
            test.clearTransactions()
            test.resetToDefaultState()
        }
        return test
    }

    private enum LocalStoreError: Error { case wrongCatalog(String) }

    private func launch(fresh:Bool = true) {
        app.launchArguments = ["-quiet","-uitest","-home","-sampleAds"] + (fresh ? ["-fresh"] : [])
        app.launchEnvironment["HONEYDUNE_LOCAL_STORE"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["store.fromHome"].waitForExistence(timeout:20))
    }

    private func press(_ id:String) {
        let button=app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout:12),"Missing \(id)")
        XCTAssertTrue(button.wait(for:\.isHittable,toEqual:true,timeout:5))
        XCTAssertTrue(button.wait(for:\.isEnabled,toEqual:true,timeout:5))
        button.tap()
    }

    private func proof(_ name:String) {
        let file=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        file.name=name
        file.lifetime = .keepAlways
        add(file)
    }

    func testStorefrontAndAdFreeBonus() async throws {
        let catalog = try await openCatalog()
        XCTAssertTrue(app.buttons["store.buy"].waitForExistence(timeout:12))
        XCTAssertTrue(app.buttons["store.buy"].label.contains("$1.99"))
        proof("Local one time price")
        press("store.buy")
        XCTAssertTrue(app.staticTexts["store.owned"].waitForExistence(timeout:12))
        proof("Removed")
        XCTAssertEqual(catalog.allTransactions().filter { $0.productIdentifier == offer }.count,1)
        press("store.return")
        press("home.bakery")
        press("guest.0")
        press("wallet")
        XCTAssertTrue(app.buttons["watch.tips"].waitForExistence(timeout:5))
        XCTAssertEqual(app.buttons["watch.tips"].label,"Claim 35 coins")
        press("watch.tips")
        XCTAssertTrue(app.staticTexts["rewarded.tips"].waitForExistence(timeout:5))
        proof("Bonus with no video")
        press("dismiss")
        app.terminate()
        launch(fresh:false)
        let button = app.buttons["store.fromHome"]
        XCTAssertTrue(button.wait(for:\.label,toEqual:"Ad-free",timeout:12))
        press("store.fromHome")
        XCTAssertTrue(app.staticTexts["store.owned"].waitForExistence(timeout:6))
        press("store.restore")
        XCTAssertTrue(app.staticTexts["store.status"].wait(for:\.label,toEqual:"Purchase restored.",timeout:12))
        proof("Restored")
        let order = try XCTUnwrap(catalog.allTransactions().first { $0.productIdentifier == offer })
        try catalog.refundTransaction(identifier:order.identifier)
        XCTAssertTrue(app.buttons["store.buy"].waitForExistence(timeout:8))
        XCTAssertFalse(app.staticTexts["store.owned"].exists)
        proof("Refunded")
    }
}
#endif

