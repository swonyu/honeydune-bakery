import XCTest
@testable import Honeydune

/// Use a directory at exactly one file's URL to fail a real atomic write.
/// All paths are restricted to a disposable per-test directory.
final class WriteFailureTests: XCTestCase {
    private func freshDisk() throws -> SaveGame {
        let dir = FileManager.default.temporaryDirectory.appending(path: "Blocked-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return SaveGame(folder: dir)
    }

    @MainActor private func blockNext(_ file: SaveGame) throws -> URL {
        let revision = file.load(now: Counter.now).0.revision + 1
        let slot = file.url(revision % 2)
        if FileManager.default.fileExists(atPath: slot.path) { try FileManager.default.removeItem(at: slot) }
        try FileManager.default.createDirectory(at: slot, withIntermediateDirectories: false)
        return slot
    }

    @MainActor func testFailedAdCreditConfirmsOnlyAfterRetryAndSurvivesRestartOnce() throws {
        let disk = try freshDisk()
        let desk = Counter(file: disk)
        _ = try XCTUnwrap(desk.game.serve(desk.game.orders[0], now: Counter.now))
        desk.save()
        let old = desk.game
        let bonus = try XCTUnwrap(old.bonus(for: .tips))
        let obstruction = try blockNext(disk)
        desk.open(.till)
        XCTAssertFalse(desk.deposit(bonus))
        XCTAssertEqual(desk.diskStatus, .unavailable)
        XCTAssertEqual(desk.pendingBonus, bonus)
        XCTAssertNil(desk.page)
        XCTAssertEqual(desk.game.coins, old.coins + 35)
        XCTAssertFalse(desk.deposit(bonus))
        XCTAssertEqual(try BakeryBackup(desk.game).bakery.coins, old.coins + 35)
        try FileManager.default.removeItem(at: obstruction)
        desk.retryStorage()
        XCTAssertNil(desk.pendingBonus)
        XCTAssertEqual(desk.diskStatus, .clean)
        let again = Counter(file: disk)
        XCTAssertEqual(again.game, desk.game)
        XCTAssertFalse(again.deposit(bonus))
        XCTAssertEqual(again.game.coins, old.coins + 35)
    }

    @MainActor func testFailedRestoreDoesNotSpendTheOnlyUndo() throws {
        let disk = try freshDisk()
        let desk = Counter(file: disk)
        XCTAssertTrue(desk.game.rename("Blue cup"))
        desk.save()
        let first = desk.game
        var red = Bakery(now: Counter.now)
        XCTAssertTrue(red.rename("Red cup"))
        try desk.restore(BakeryBackup(red))
        let undo = try XCTUnwrap(desk.previousBakery())
        XCTAssertEqual(undo.bakery, first)
        let obstacle = try blockNext(disk)
        XCTAssertThrowsError(try desk.restore(undo))
        XCTAssertEqual(desk.game, red)
        XCTAssertEqual(desk.previousBakery(), undo)
        try FileManager.default.removeItem(at: obstacle)
        let reopened = Counter(file: disk)
        XCTAssertEqual(reopened.game, red)
        XCTAssertEqual(reopened.previousBakery(), undo)
        try reopened.restore(undo)
        XCTAssertEqual(Counter(file: disk).game, first)
        XCTAssertEqual(Counter(file: disk).previousBakery()?.bakery, red)
    }

    @MainActor func testUnsavedPurchaseStopsFurtherShoppingAndRetryPersistsItOnce() throws {
        let disk = try freshDisk()
        let desk = Counter(file: disk)
        desk.game.earn(1_000)
        let price = try XCTUnwrap(desk.game.cost(.oven))
        desk.save()
        desk.open(.shop)
        let obstacle = try blockNext(disk)
        desk.purchase(.oven)
        XCTAssertEqual(desk.diskStatus, .unavailable)
        XCTAssertNil(desk.page)
        XCTAssertEqual(desk.game.level(.oven), 1)
        let pending = desk.game
        desk.page = .shop
        desk.purchase(.trays)
        XCTAssertEqual(desk.game, pending)
        XCTAssertNil(desk.page)
        desk.open(.backups)
        XCTAssertEqual(desk.page, .backups)
        let copy = try BakeryBackup(pending).encode()
        XCTAssertEqual(try BakeryBackup.decode(copy).bakery, pending)
        desk.dismissPage()
        desk.retryStorage()
        XCTAssertEqual(desk.diskStatus, .unavailable)
        try FileManager.default.removeItem(at: obstacle)
        desk.retryStorage()
        XCTAssertEqual(desk.diskStatus, .clean)
        XCTAssertEqual(desk.game.coins, 1_025 - price)
        XCTAssertEqual(Counter(file: disk).game, pending)
    }

    @MainActor func testFailedLastSaleOffersExportBeforeClosingAndPaysOnce() throws {
        let disk = try freshDisk()
        let desk = Counter(file: disk)
        for _ in 0..<7 {
            let order = desk.game.orders[0]
            for item in order.treats where desk.game.plates[item.id].stock == 0 {
                XCTAssertTrue(desk.game.start(item, now: Counter.now - 10))
            }
            desk.game.settle(now: Counter.now)
            XCTAssertNotNil(desk.game.serve(order, now: Counter.now))
        }
        let order = desk.game.orders[0]
        for item in order.treats where desk.game.plates[item.id].stock == 0 {
            XCTAssertTrue(desk.game.start(item, now: Counter.now - 10))
        }
        desk.game.settle(now: Counter.now)
        desk.save()
        let obstacle = try blockNext(disk)
        desk.serve(0)
        XCTAssertTrue(desk.game.awaitingChoice)
        let closing = desk.game
        XCTAssertEqual(desk.diskStatus, .unavailable)
        desk.open(.backups)
        XCTAssertEqual(desk.page, .backups)
        XCTAssertEqual(try BakeryBackup.decode(BakeryBackup(closing).encode()).bakery, closing)
        desk.dismissPage()
        desk.resumeSheets()
        XCTAssertNil(desk.page)
        try FileManager.default.removeItem(at: obstacle)
        desk.retryStorage()
        XCTAssertEqual(desk.page, .closeDay)
        XCTAssertEqual(Counter(file: disk).game, closing)
        desk.tomorrow(closing.dailyOptions[0])
        XCTAssertEqual(desk.game.day, 2)
        desk.tomorrow(closing.dailyOptions[0])
        XCTAssertEqual(desk.game.coins, closing.coins + closing.closingReward)
        XCTAssertEqual(Counter(file: disk).game, desk.game)
    }

    @MainActor func testOlderUndoFileStaysReachableAfterLatestAutosave() throws {
        let disk = try freshDisk()
        var original = Bakery(now: Counter.now)
        XCTAssertTrue(original.rename("White mint"))
        try BakeryBackup(original).encode().write(to: disk.folder.appending(path: "previous-bakery.json"))
        let current = Bakery(now: Counter.now)
        try disk.save(SavedGame(bakery: current, version: 5, revision: 1))
        let desk = Counter(file: disk)
        XCTAssertEqual(desk.previousBakery()?.bakery, original)
        desk.save()
        let reopened = Counter(file: disk)
        XCTAssertEqual(reopened.previousBakery()?.bakery, original)
        try reopened.restore(BakeryBackup(original))
        XCTAssertEqual(reopened.previousBakery()?.bakery, current)
        reopened.reset()
        XCTAssertNil(Counter(file: disk).previousBakery())
    }
}
