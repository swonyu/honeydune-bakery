import Foundation
import XCTest
@testable import Honeydune

final class RushLedgerTests: XCTestCase {
    private let time: TimeInterval = 240_000

    func testShopSalesAndRushTipsShareWalletWithoutMixingServiceCounts() throws {
        var bakery = Bakery(now: time, seed: 19)
        let initialCoins = bakery.coins
        let sale = try XCTUnwrap(bakery.serve(bakery.orders[0], now: time))
        let first = receipt(id: 1, kitchen: 1, served: 3, score: 375, chain: 2, links: 1, stars: 1, tips: 30)
        XCTAssertTrue(bakery.credit(first))
        XCTAssertEqual(bakery.coins, initialCoins + sale.coins + 30)
        XCTAssertEqual(bakery.earned, sale.coins + 30)
        XCTAssertEqual(bakery.dayIncome, sale.coins + 30)
        XCTAssertEqual(bakery.served, 1)
        XCTAssertEqual(bakery.career.totalDishes, 3)
        XCTAssertEqual(bakery.career.totalLinked, 1)
        XCTAssertEqual(bakery.career.lifetimeTips, 30)
        XCTAssertEqual(bakery.career.record(1), ServiceRecord(stars: 1, score: 375, served: 3, longestChain: 2, shifts: 1))
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    func testDuplicateAndOutOfSequenceReceiptsLeaveEntireSaveUnchanged() {
        var bakery = Bakery(now: time, seed: 19)
        let first = receipt(id: 1, kitchen: 1)
        XCTAssertTrue(bakery.credit(first))
        let committed = bakery
        XCTAssertFalse(bakery.credit(first))
        XCTAssertFalse(bakery.credit(receipt(id: 3, kitchen: 2)))
        XCTAssertFalse(bakery.credit(receipt(id: 2, kitchen: 2, links: 3)))
        XCTAssertFalse(bakery.credit(receipt(id: 2, kitchen: 2, tips: 421)))
        XCTAssertEqual(bakery, committed)
        XCTAssertTrue(bakery.credit(receipt(id: 2, kitchen: 2)))
        XCTAssertEqual(bakery.career.finished, 2)
    }

    func testBonusIsTiedToExactCurrentReceiptAndSurvivesBackup() throws {
        var bakery = Bakery(now: time, seed: 19)
        let first = receipt(id: 1, kitchen: 1)
        let second = receipt(id: 2, kitchen: 2)
        XCTAssertTrue(bakery.credit(first))
        XCTAssertTrue(bakery.credit(second))
        let noBonus = bakery
        XCTAssertFalse(bakery.extraTips(for: first))
        XCTAssertFalse(bakery.extraTips(for: receipt(id: 2, kitchen: 2, tips: second.tips + 1)))
        XCTAssertEqual(bakery, noBonus)
        XCTAssertTrue(bakery.extraTips(for: second))
        XCTAssertEqual(bakery.coins, noBonus.coins + second.tips)
        XCTAssertEqual(bakery.career.lifetimeTips, first.tips + 2 * second.tips)
        XCTAssertEqual(bakery.career.last?.extra, true)

        var restored = try BakeryBackup.decode(BakeryBackup(bakery).encode()).bakery
        XCTAssertEqual(restored, bakery)
        XCTAssertFalse(restored.extraTips(for: second))
        let credited = try XCTUnwrap(restored.career.last)
        XCTAssertFalse(restored.extraTips(for: credited))
        XCTAssertEqual(restored, bakery)
    }

    func testOnlyContiguousStoryClearsUnlockKitchens() {
        var bakery = Bakery(now: time, seed: 19)
        XCTAssertEqual(bakery.career.latest, 1)
        XCTAssertFalse(bakery.career.allows(0))
        XCTAssertFalse(bakery.career.allows(2))
        XCTAssertFalse(bakery.credit(receipt(id: 1, kitchen: 2)))
        let empty = receipt(id: 1, kitchen: 1, served: 0, score: 0, chain: 0, stars: 0, tips: 0)
        XCTAssertTrue(bakery.credit(empty))
        XCTAssertFalse(bakery.extraTips(for: empty))
        XCTAssertFalse(bakery.credit(receipt(id: 2, kitchen: 2)))
        XCTAssertEqual(bakery.career.record(1).shifts, 1)
        XCTAssertEqual(bakery.career.cleared, 0)
        XCTAssertEqual(bakery.coins, 25)

        for kitchen in 1...30 {
            let id = kitchen + 1
            XCTAssertFalse(bakery.credit(receipt(id: id, kitchen: kitchen + 1)))
            XCTAssertTrue(bakery.credit(receipt(id: id, kitchen: kitchen)))
            XCTAssertEqual(bakery.career.cleared, kitchen)
            XCTAssertEqual(bakery.career.latest, min(30, kitchen + 1))
        }
        XCTAssertEqual(bakery.career.stars, 30)
        XCTAssertFalse(bakery.career.allows(31))
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    func testReplayKeepsEachStoryBestAndCountsAllReceipts() {
        var bakery = Bakery(now: time, seed: 19)
        XCTAssertTrue(bakery.credit(receipt(id: 1, kitchen: 1, served: 7, score: 900, chain: 6, links: 2, stars: 3, tips: 80)))
        XCTAssertTrue(bakery.credit(receipt(id: 2, kitchen: 1, served: 4, score: 950, chain: 3, links: 1, stars: 2, tips: 60)))
        XCTAssertEqual(bakery.career.record(1), ServiceRecord(stars: 3, score: 950, served: 7, longestChain: 6, shifts: 2))
        XCTAssertEqual(bakery.career.totalDishes, 11)
        XCTAssertEqual(bakery.career.totalLinked, 3)
        XCTAssertEqual(bakery.career.lifetimeTips, 140)
        XCTAssertEqual(bakery.career.latest, 2)
    }

    func testDailyChangesAtUTCMidnightAndKeepsItsBestOutsideStoryProgress() {
        let previous = Date(timeIntervalSince1970: -0.5)
        let beforeMidnight = Date(timeIntervalSince1970: 86_399.5)
        let midnight = Date(timeIntervalSince1970: 86_400)
        XCTAssertEqual(RushLedger.dateKey(at: previous), -1)
        XCTAssertEqual(RushLedger.dateKey(at: beforeMidnight), 0)
        XCTAssertEqual(RushLedger.dateKey(at: midnight), 1)
        XCTAssertEqual(Set((-29..<0).map(RushLedger.dailyKitchen(on:))), Set(2...30))
        let day = RushLedger.dateKey(at: midnight)
        let kitchen = RushLedger.dailyKitchen(on: day)
        let nextKitchen = RushLedger.dailyKitchen(on: day + 1)
        var bakery = Bakery(now: time, seed: 19)

        XCTAssertFalse(bakery.credit(receipt(id: 1, kitchen: 1, day: day)))
        XCTAssertTrue(bakery.credit(receipt(id: 1, kitchen: kitchen, served: 7, score: 900, stars: 3, tips: 80, day: day)))
        XCTAssertTrue(bakery.credit(receipt(id: 2, kitchen: kitchen, served: 3, score: 375, tips: 30, day: day)))
        XCTAssertEqual(bakery.career.today, DailyRun(date: day, score: 900, kitchen: kitchen, served: 7))
        XCTAssertTrue(bakery.credit(receipt(id: 3, kitchen: nextKitchen, served: 3, score: 400, tips: 31, day: day + 1)))
        XCTAssertEqual(bakery.career.today, DailyRun(date: day + 1, score: 400, kitchen: nextKitchen, served: 3))
        XCTAssertEqual(bakery.career.latest, 1)
        XCTAssertEqual(bakery.career.stars, 0)
        XCTAssertEqual(bakery.career.record(kitchen), ServiceRecord())
        XCTAssertEqual(bakery.career.finished, 3)
        XCTAssertEqual(bakery.career.totalDishes, 13)
        XCTAssertEqual(bakery.career.lifetimeTips, 141)
    }

    func testBackupRejectsLockedStageAndTipsBeyondEarned() throws {
        var bakery = Bakery(now: time, seed: 19)
        XCTAssertTrue(bakery.credit(receipt(id: 1, kitchen: 1)))
        let valid = try BakeryBackup(bakery).encode()
        XCTAssertEqual(try BakeryBackup.decode(valid).bakery, bakery)
        var wrapper = try XCTUnwrap(JSONSerialization.jsonObject(with: valid) as? [String: Any])
        var shop = try XCTUnwrap(wrapper["bakery"] as? [String: Any])
        let ledger = try XCTUnwrap(shop["rush"] as? [String: Any])
        var invalid = ledger
        invalid["lifetimeTips"] = bakery.earned + 1
        shop["rush"] = invalid
        wrapper["bakery"] = shop
        assertInvalid(try JSONSerialization.data(withJSONObject: wrapper))

        invalid = ledger
        var stages = try XCTUnwrap(ledger["stages"] as? [[String: Any]])
        stages[2] = stages[0]
        invalid["stages"] = stages
        var last = try XCTUnwrap(ledger["last"] as? [String: Any])
        last["id"] = 2
        invalid["last"] = last
        shop["rush"] = invalid
        wrapper["bakery"] = shop
        assertInvalid(try JSONSerialization.data(withJSONObject: wrapper))
    }

    func testOldSaveWithoutLedgerCanStartRushButOldVersionCannotCarryLedger() throws {
        let legacy = SavedGame(bakery: Bakery(now: time, seed: 19), version: 7, revision: 12)
        let read = try JSONDecoder().decode(SavedGame.self, from: JSONEncoder().encode(legacy))
        XCTAssertTrue(read.readable)
        XCTAssertNil(read.bakery.rush)
        XCTAssertEqual(read.bakery.career.latest, 1)
        var bakery = read.bakery
        XCTAssertTrue(bakery.credit(receipt(id: 1, kitchen: 1)))
        XCTAssertTrue(SavedGame(bakery: bakery, revision: 13).readable)
        XCTAssertFalse(SavedGame(bakery: bakery, version: 7, revision: 13).readable)

        let data = try BakeryBackup(bakery).encode()
        var wrapper = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        wrapper["version"] = 7
        assertInvalid(try JSONSerialization.data(withJSONObject: wrapper))
        wrapper["version"] = SavedGame.currentVersion + 1
        XCTAssertThrowsError(try BakeryBackup.decode(JSONSerialization.data(withJSONObject: wrapper))) { error in
            XCTAssertEqual(error as? BakeryBackup.Failure, .newerVersion)
        }
    }

    func testSaveRecoveryKeepsValidRushAndRecognizesNewerSlot() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "HoneyduneRushTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let storage = SaveGame(folder: folder)
        var bakery = Bakery(now: time, seed: 19)
        XCTAssertTrue(bakery.credit(receipt(id: 1, kitchen: 1)))
        let intact = SavedGame(bakery: bakery, revision: 1)
        try storage.save(intact)
        XCTAssertEqual(storage.load(now: time).0, intact)
        XCTAssertEqual(storage.load(now: time).1, .clean)

        let impossibleLinkedTotal = bakery.career.totalDishes + 1
        bakery.rush?.totalLinked = impossibleLinkedTotal
        let corrupt = SavedGame(bakery: bakery, revision: 2)
        XCTAssertThrowsError(try storage.save(corrupt))
        try JSONEncoder().encode(corrupt).write(to: storage.url(0))
        let recovered = storage.load(now: time)
        XCTAssertEqual(recovered.0, intact)
        XCTAssertEqual(recovered.1, .recovered)

        let future = try JSONEncoder().encode(SavedGame(bakery: bakery, version: SavedGame.currentVersion + 1, revision: 2))
        try future.write(to: storage.url(0))
        let protected = storage.load(now: time)
        XCTAssertEqual(protected.1, .newerVersion)
        XCTAssertTrue(protected.1.protectsFiles)
        XCTAssertFalse(protected.1.canReplace)
    }

    func testPostcardsOnlyUnlockOnceAndOnlyInSolo() {
        var bakery=Bakery(now:time,seed:51)
        let openings=[6:"Rose Market is open!",12:"Pearl Pier is open!",18:"Cloud Terrace is open!",
                      24:"Lantern Court is open!",30:"All 30 cleared!"]
        for n in 1...30 {
            let attempt=receipt(id:n,kitchen:n,stars:n==1 ? 1:3)
            XCTAssertNil(bakery.career.milestone(for:receipt(id:n,kitchen:n,stars:0)))
            XCTAssertNil(bakery.career.milestone(for:receipt(id:n,kitchen:n,day:20261214)))
            let pair=KitchenReceipt(id:n,kitchen:n,served:3,score:420,chain:1,links:1,stars:3,tips:6,daily:nil,team:true)
            XCTAssertNil(bakery.career.milestone(for:pair))
            XCTAssertEqual(bakery.career.milestone(for:attempt),openings[n])
            XCTAssertTrue(bakery.credit(attempt))
            XCTAssertNil(bakery.career.milestone(for:attempt))
        }
        let finish=receipt(id:31,kitchen:1,stars:3)
        XCTAssertEqual(bakery.career.milestone(for:finish),"All 90 stars!")
        XCTAssertTrue(bakery.credit(finish))
        XCTAssertNil(bakery.career.milestone(for:finish))
        XCTAssertEqual(bakery.career.stars,90)
    }

    private func receipt(id: Int, kitchen: Int, served: Int = 2, score: Int = 250, chain: Int = 2,
                         links: Int = 0, stars: Int = 1, tips: Int = 25, day: Int? = nil) -> KitchenReceipt {
        KitchenReceipt(id: id, kitchen: kitchen, served: served, score: score,
                       chain: chain, links: links, stars: stars, tips: tips, daily: day)
    }

    private func assertInvalid(_ data: Data, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try BakeryBackup.decode(data), file: file, line: line) { error in
            XCTAssertEqual(error as? BakeryBackup.Failure, .invalid, file: file, line: line)
        }
    }
}
