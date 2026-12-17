import Foundation
import Observation
import StoreKit

@MainActor
@Observable
final class PatronPass {
    static let productID = "com.honeydune.bakery.removeads"

    enum Status: Equatable {
        case idle, pending, cancelled, unavailable, unverified
        case purchased, restored, nothingToRestore, revoked
    }

    private enum Mode {
        case disabled, xcode, appStore, session

        static var configured: Self {
            #if DEBUG && targetEnvironment(simulator)
            ProcessInfo.processInfo.environment["HONEYDUNE_LOCAL_STORE"] == "1" ? .xcode : .disabled
            #elseif HONEYDUNE_APP_STORE && !DEBUG && !targetEnvironment(simulator)
            .appStore
            #else
            .disabled
            #endif
        }
    }

    private let mode: Mode
    private(set) var owned = false
    private(set) var hasCheckedEntitlement = false
    private(set) var busy = false
    private(set) var status: Status = .idle
    private var product: Product?
    var price: String? { product?.displayPrice }
    var storeEnabled: Bool { mode != .disabled }

    @ObservationIgnored private var startup: Task<Void, Never>?
    @ObservationIgnored private var listener: Task<Void, Never>?
    @ObservationIgnored private var entitlementRead: Task<Void, Never>?

    convenience init() { self.init(mode: .configured) }

    private init(mode: Mode) {
        self.mode = mode
        if mode == .disabled {
            hasCheckedEntitlement = true
            status = .unavailable
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    static func forLocalStoreTests() -> PatronPass { PatronPass(mode: .session) }
    #endif

    deinit { listener?.cancel() }

    func start() async {
        guard storeEnabled else { return }
        if let startup {
            await startup.value
            return
        }
        let task = Task { [self] in
            guard await authorizedStore() else { return }
            listener = Task { [weak self] in
                for await result in Transaction.updates {
                    guard let self, !Task.isCancelled else { break }
                    await self.receive(result)
                }
            }
            await readEntitlements()
            await fetchPrice()
        }
        startup = task
        await task.value
        if listener == nil { startup = nil }
    }

    func refreshEntitlements() async {
        guard startup != nil else {
            await start()
            return
        }
        await startup?.value
        guard listener != nil else { return }
        await readEntitlements()
    }

    func refreshPrice() async {
        guard storeEnabled, !busy else { return }
        busy = true
        defer { busy = false }
        if startup == nil {
            await start()
            return
        }
        await startup?.value
        guard await authorizedStore() else { return }
        await fetchPrice()
    }

    func purchase() async {
        guard storeEnabled, !busy, !owned, status != .pending else { return }
        busy = true
        defer { busy = false }
        await start()
        guard !owned, status != .pending, let product, await authorizedStore() else { return }
        do {
            switch try await product.purchase() {
            case .success(let result):
                await receive(result)
            case .userCancelled:
                if !owned { status = .cancelled }
            case .pending:
                if !owned { status = .pending }
            @unknown default:
                status = .unavailable
            }
        } catch StoreKitError.userCancelled {
            if !owned { status = .cancelled }
        } catch {
            status = .unavailable
        }
    }

    // Only invoked from a user's explicit Restore Purchases action.
    func restore() async {
        guard storeEnabled, !busy else { return }
        busy = true
        defer { busy = false }
        await start()
        guard await authorizedStore() else { return }
        do {
            try await AppStore.sync()
            await readEntitlements()
            if owned {
                status = .restored
            } else if status != .unverified && status != .pending {
                status = .nothingToRestore
            }
        } catch StoreKitError.userCancelled {
            if status != .pending { status = .cancelled }
        } catch {
            if status != .pending { status = .unavailable }
        }
    }

    private func authorizedStore() async -> Bool {
        switch mode {
        case .disabled: return false
        case .appStore: return true
        case .session:
            // XCTest verifies the local StoreKitTest environment before it
            // constructs this instance. This case has no non-test entry point.
            return true
        case .xcode:
            #if DEBUG && targetEnvironment(simulator)
            // The marker exists only in our Xcode catalog. Querying the app
            // transaction on a bare simulator can display a sign-in prompt.
            let marker = "test.honeydune.catalog.D76FCB50"
            if let item = try? await Product.products(for: [marker]).first,
               item.id == marker && item.type == .consumable { return true }
            #endif
            product = nil
            status = .unavailable
            hasCheckedEntitlement = true
            return false
        }
    }

    private func fetchPrice() async {
        let products = try? await Product.products(for: [Self.productID])
        product = products?.first { $0.id == Self.productID && $0.type == .nonConsumable }
        if product == nil {
            if !owned && status == .idle { status = .unavailable }
        } else if status == .unavailable {
            status = .idle
        }
    }

    // Serialize reads because startup, scene activation and a transaction update can overlap.
    private func readEntitlements(expecting expected: Bool? = nil) async {
        let previous = entitlementRead
        let task = Task {
            await previous?.value
            var found = false
            var failedVerification = false
            // A newly delivered transaction can arrive before the entitlement
            // sequence changes. Keep the previous state while it catches up.
            for delay in [0, 80, 180, 400, 800] {
                if delay>0 {
                    do { try await Task.sleep(for:.milliseconds(delay)) }
                    catch { return }
                }
                found = false
                failedVerification = false
                for await result in Transaction.currentEntitlements {
                    switch result {
                    case .verified(let transaction) where matches(transaction):
                        #if DEBUG && targetEnvironment(simulator)
                        if mode == .session {
                            print("PASS-PROBE read id=\(transaction.id) date=\(transaction.purchaseDate.timeIntervalSince1970) revoked=\(transaction.revocationDate != nil) state=\(status)")
                        }
                        #endif
                        if transaction.revocationDate == nil { found = true }
                    case .unverified(let transaction, _) where transaction.productID == Self.productID:
                        failedVerification = true
                    default:
                        continue
                    }
                }
                if expected == nil || found == expected || failedVerification { break }
            }
            let wasOwned = owned
            owned = found
            hasCheckedEntitlement = true
            if !found && failedVerification {
                status = .unverified
            } else if !found && wasOwned {
                status = .revoked
            } else if status == .unverified {
                status = .idle
            }
        }
        entitlementRead = task
        await task.value
    }

    private func receive(_ result: VerificationResult<Transaction>) async {
        switch result {
        case .verified(let transaction) where matches(transaction):
            #if DEBUG && targetEnvironment(simulator)
            if mode == .session {
                print("PASS-PROBE receive id=\(transaction.id) date=\(transaction.purchaseDate.timeIntervalSince1970) revoked=\(transaction.revocationDate != nil) state=\(status)")
            }
            #endif
            await readEntitlements(expecting:transaction.revocationDate == nil)
            if owned {
                status = .purchased
            } else if transaction.revocationDate != nil {
                status = .revoked
            } else {
                if status != .unverified { status = .unavailable }
                return
            }
            await transaction.finish()
        case .unverified(let transaction, _) where transaction.productID == Self.productID:
            status = .unverified
        default:
            break
        }
    }

    private func matches(_ transaction: Transaction) -> Bool {
        transaction.productID == Self.productID && transaction.productType == .nonConsumable
            && (mode == .appStore ? transaction.environment != .xcode : transaction.environment == .xcode)
    }
}
