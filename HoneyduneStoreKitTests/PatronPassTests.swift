#if DEBUG && targetEnvironment(simulator)
import StoreKit
import StoreKitTest
import XCTest
@testable import Honeydune

@MainActor
final class PatronPassTests: XCTestCase {
    private let item = "com.honeydune.bakery.removeads"

    // Use StoreKitTest's local-only simulator API to identify the Xcode
    // environment before enabling a purchase or sync through the app.
    private func newSession() async throws -> SKTestSession {
        let bundle = Bundle(for: PatronPassTests.self)
        let file = try XCTUnwrap(bundle.url(forResource: "Honeydune", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: file)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.storefront = "USA"
        session.locale = Locale(identifier: "en_US")
        let marker = "test.honeydune.catalog.D76FCB50"
        let catalog = try await Product.products(for:[marker])
        guard catalog.contains(where:{$0.id==marker && $0.type == .consumable}) else {
            throw TestError.localStoreRequired
        }
        let proof = try await session.buyProduct(identifier: marker)
        guard proof.environment == .xcode, proof.appBundleID == Bundle.main.bundleIdentifier else {
            throw TestError.localStoreRequired
        }
        session.clearTransactions()
        addTeardownBlock {
            session.clearTransactions()
            session.resetToDefaultState()
        }
        return session
    }

    func testLocalCatalogContainsTheCorrectPrice() async throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Honeydune", withExtension: "storekit"))
        let store = try SKTestSession(contentsOf: url)
        store.resetToDefaultState()
        store.disableDialogs = true
        defer { store.resetToDefaultState() }
        let products = try await Product.products(for: [item])
        XCTAssertEqual(products.first?.displayPrice, "$1.99")
    }

    func testOrdinaryTestHostHasNoStore() async {
        let pass = PatronPass()
        XCTAssertFalse(pass.storeEnabled)
        guard !pass.storeEnabled else { return }
        await pass.start()
        await pass.purchase()
        await pass.restore()
        XCTAssertTrue(pass.hasCheckedEntitlement)
        XCTAssertFalse(pass.owned)
        XCTAssertNil(pass.price)
        XCTAssertEqual(pass.status, .unavailable)
    }

    func testPurchaseIsNonConsumableAndSurvivesRestartAndRestore() async throws {
        let session = try await newSession()
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        let products = try await Product.products(for: [item])
        let product = try XCTUnwrap(products.first)
        XCTAssertEqual(product.id, item)
        XCTAssertEqual(product.type, .nonConsumable)
        XCTAssertEqual(product.price, Decimal(199) / 100)
        XCTAssertEqual(pass.price, product.displayPrice)
        XCTAssertTrue(pass.hasCheckedEntitlement)
        XCTAssertFalse(pass.owned)

        await pass.purchase()
        XCTAssertTrue(pass.owned)
        XCTAssertEqual(pass.status, .purchased)
        XCTAssertFalse(pass.busy)
        await pass.purchase()
        XCTAssertEqual(session.allTransactions().filter { $0.productIdentifier == item }.count, 1)

        let relaunched = PatronPass.forLocalStoreTests()
        await relaunched.start()
        XCTAssertTrue(relaunched.owned)
        await relaunched.restore()
        XCTAssertTrue(relaunched.owned)
        XCTAssertEqual(relaunched.status, .restored)
    }

    func testRestoreWithNoPurchase() async throws {
        let session = try await newSession()
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        await pass.restore()
        XCTAssertEqual(pass.status, .nothingToRestore)
        XCTAssertFalse(pass.owned)
        XCTAssertTrue(session.allTransactions().isEmpty)
    }

    func testPendingPurchaseOnlyUnlocksAfterApproval() async throws {
        let session = try await newSession()
        session.askToBuyEnabled = true
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        await pass.purchase()
        XCTAssertEqual(pass.status, .pending)
        XCTAssertFalse(pass.busy)
        XCTAssertFalse(pass.owned)
        let transaction = try XCTUnwrap(session.allTransactions().first {
            $0.productIdentifier == item && $0.pendingAskToBuyConfirmation
        })
        print("PASS-PROBE pending id=\(transaction.identifier)")
        await pass.restore()
        print("PASS-PROBE synced rows=\(session.allTransactions().map { ($0.identifier, $0.pendingAskToBuyConfirmation) })")
        XCTAssertEqual(pass.status, .pending)
        XCTAssertFalse(pass.owned)
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .appStoreSync)
        await pass.restore()
        XCTAssertEqual(pass.status, .pending)
        await pass.purchase()
        XCTAssertEqual(session.allTransactions().filter { $0.productIdentifier == item }.count,1)
        try session.approveAskToBuyTransaction(identifier: transaction.identifier)
        print("PASS-PROBE approved rows=\(session.allTransactions().map { ($0.identifier, $0.pendingAskToBuyConfirmation) })")
        try await waitFor { pass.owned && pass.status == .purchased }
    }

    func testRefundUpdatesRunningAndRelaunchedApp() async throws {
        let session = try await newSession()
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        _ = try await session.buyProduct(identifier: item)
        try await waitFor { pass.owned }
        let refunded = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == item })
        try session.refundTransaction(identifier: refunded.identifier)
        try await waitFor { !pass.owned && pass.status == .revoked }
        let relaunched = PatronPass.forLocalStoreTests()
        await relaunched.start()
        XCTAssertFalse(relaunched.owned)
    }

    func testRepurchaseAfterARefundRestoresAccess() async throws {
        let session = try await newSession()
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        await pass.purchase()
        XCTAssertTrue(pass.owned)
        let original=try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == item })
        try session.refundTransaction(identifier:original.identifier)
        try await waitFor { !pass.owned && pass.status == .revoked }
        await pass.purchase()
        XCTAssertTrue(pass.owned)
        XCTAssertEqual(pass.status,.purchased)
        let fresh=PatronPass.forLocalStoreTests()
        await fresh.start()
        XCTAssertTrue(fresh.owned)
    }

    func testCancelledPurchaseDoesNotUnlock() async throws {
        let session = try await newSession()
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        await pass.purchase()
        XCTAssertEqual(pass.status, .cancelled)
        XCTAssertFalse(pass.owned)
        XCTAssertFalse(pass.busy)
    }

    func testCatalogFailureCanRetryWithoutAnEntitlement() async throws {
        let session = try await newSession()
        let failure = StoreKitError.networkError(URLError(.notConnectedToInternet))
        try await session.setSimulatedError(.generic(failure), forAPI: .loadProducts)
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        XCTAssertNil(pass.price)
        XCTAssertFalse(pass.owned)
        XCTAssertTrue(pass.hasCheckedEntitlement)
        XCTAssertEqual(pass.status, .unavailable)
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        await pass.refreshPrice()
        XCTAssertNotNil(pass.price)
        XCTAssertEqual(pass.status, .idle)
        XCTAssertTrue(session.allTransactions().isEmpty)
    }

    func testFailedRestorePreservesVerifiedPurchase() async throws {
        let session = try await newSession()
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        _ = try await session.buyProduct(identifier: item)
        try await waitFor { pass.owned && pass.status == .purchased }
        XCTAssertTrue(pass.owned)
        let failure = StoreKitError.networkError(URLError(.notConnectedToInternet))
        try await session.setSimulatedError(.generic(failure), forAPI: .appStoreSync)
        await pass.restore()
        XCTAssertEqual(pass.status, .unavailable)
        XCTAssertTrue(pass.owned)
        XCTAssertFalse(pass.busy)
    }

    func testUnverifiedEntitlementCannotUnlock() async throws {
        let session = try await newSession()
        let pass = PatronPass.forLocalStoreTests()
        await pass.start()
        // Invalidate the signature while issuing the transaction. A previously
        // delivered, valid receipt is still valid when read from the local cache.
        try await session.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)
        await pass.purchase()
        XCTAssertFalse(pass.owned)
        XCTAssertEqual(pass.status, .unverified)
        await pass.refreshEntitlements()
        XCTAssertFalse(pass.owned)
    }

    private enum TestError: Error { case localStoreRequired, updateTimedOut }

    // Poll observable state only, never StoreKit itself. Bound asynchronous delivery.
    private func waitFor(_ condition: () -> Bool) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(10))
        while !condition() {
            guard clock.now < deadline else { throw TestError.updateTimedOut }
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
#endif
