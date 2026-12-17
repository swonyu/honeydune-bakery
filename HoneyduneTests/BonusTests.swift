import Foundation
import XCTest
@testable import Honeydune

final class BonusTests: XCTestCase {
    private let time: TimeInterval = 10_000

    func testTipsOpenAfterFirstSaleAndResetOnNextGameDay() throws {
        var bakery = Bakery(now: time, seed: 21)
        XCTAssertNil(bakery.bonus(for: .tips))

        let sale = try XCTUnwrap(bakery.serve(bakery.orders[0], now: time))
        XCTAssertEqual(bakery.coins, 25 + sale.coins)
        let first = try XCTUnwrap(bakery.bonus(for: .tips))
        assertCoinClaim(first, source: .tips, amount: 35, in: &bakery)

        try finishShift(in: &bakery)
        XCTAssertTrue(bakery.newDay(.generous))
        XCTAssertNil(bakery.bonuses)
        let next = try XCTUnwrap(bakery.bonus(for: .tips))
        XCTAssertEqual(next.day, first.day + 1)
        let before = bakery
        XCTAssertFalse(bakery.redeem(first))
        XCTAssertEqual(bakery, before)
        assertCoinClaim(next, source: .tips, amount: 35, in: &bakery)
    }

    func testRefillUsesUpgradedCapacityAndFinishesOnlyAvailableTrays() throws {
        var bakery = Bakery(now: time, seed: 21)
        bakery.coins = 500
        XCTAssertTrue(bakery.buy(.trays, now: time))
        XCTAssertEqual(bakery.capacity, 7)
        XCTAssertNil(bakery.bonus(for: .trays))

        _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: time))
        for treat in bakery.available { bakery.plates[treat.id].stock = 7 }
        XCTAssertNil(bakery.bonus(for: .trays), "Locked plates alone do not qualify")
        bakery.plates[Treat.karak.id].stock = 6
        bakery.plates[Treat.croissant.id].stock = 0
        XCTAssertTrue(bakery.start(.croissant, now: time))
        let batch = try XCTUnwrap(bakery.plates[Treat.croissant.id].batch)
        let bonus = try XCTUnwrap(bakery.bonus(for: .trays))
        XCTAssertEqual(bonus.coins, 0)
        XCTAssertTrue(SavedGame(bakery: bakery).readable)

        var expected = bakery
        expected.plates[Treat.karak.id].stock = 7
        expected.plates[Treat.croissant.id].stock = 7
        expected.plates[Treat.croissant.id].batch = nil
        expected.batches += 1
        expected.bonuses = [.trays]
        XCTAssertTrue(bakery.redeem(bonus))
        XCTAssertEqual(bakery, expected)
        XCTAssertTrue(SavedGame(bakery: bakery).readable)
        XCTAssertEqual(bakery.settle(now: batch.finish), 0)
        XCTAssertEqual(bakery, expected)
        XCTAssertFalse(bakery.redeem(bonus))
        XCTAssertEqual(bakery, expected)

        _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: batch.finish))
        XCTAssertNil(bakery.bonus(for: .trays), "Restocking again the same day is still blocked")
        let tips = try XCTUnwrap(bakery.bonus(for: .tips))
        assertCoinClaim(tips, source: .tips, amount: 35, in: &bakery)
        XCTAssertEqual(bakery.bonuses, [.trays, .tips])
    }

    func testClosingBonusPreservesOrdinaryClosingPayAndDayTransition() throws {
        var bakery = Bakery(now: time, seed: 21)
        XCTAssertNil(bakery.bonus(for: .closing))
        try finishShift(in: &bakery)
        XCTAssertNil(bakery.bonus(for: .tips))
        XCTAssertNil(bakery.bonus(for: .trays))
        let bonus = try XCTUnwrap(bakery.bonus(for: .closing))
        assertCoinClaim(bonus, source: .closing, amount: 25, in: &bakery)
        XCTAssertTrue(bakery.awaitingChoice)

        let before = bakery
        XCTAssertTrue(bakery.newDay(.generous))
        XCTAssertEqual(bakery.coins - before.coins, 25)
        XCTAssertEqual(bakery.earned - before.earned, 25)
        XCTAssertEqual(bakery.day, before.day + 1)
        XCTAssertEqual(bakery.dayIncome, 0)
        XCTAssertNil(bakery.bonuses)
        XCTAssertNil(bakery.bonus(for: .closing))
        XCTAssertTrue(SavedGame(bakery: bakery).readable)
    }

    func testTeamBonusUsesQuotedIncomeWhileStaffKeepEarning() throws {
        var bakery = Bakery(now: time, seed: 21)
        bakery.coins = 500
        XCTAssertNil(bakery.bonus(for: .team(4)))
        XCTAssertTrue(bakery.buy(.runner, now: time))
        let initial = bakery.settle(now: time + 120)
        XCTAssertEqual(initial, 8)
        XCTAssertNil(bakery.bonus(for: .team(0)))
        XCTAssertNil(bakery.bonus(for: .team(9)))
        let bonus = try XCTUnwrap(bakery.bonus(for: .team(initial)))

        XCTAssertEqual(bakery.settle(now: time + 180), 4)
        XCTAssertEqual(bakery.earned, 12)
        assertCoinClaim(bonus, source: .team(initial), amount: 8, in: &bakery)
        let later = bakery.settle(now: time + 240)
        XCTAssertEqual(later, 4)
        XCTAssertEqual(bakery.earned, 24)
        XCTAssertNil(bakery.bonus(for: .team(later)))
    }

    func testBoxRequiresActualShipmentAndKeepsItsOriginalPayAndReceipt() throws {
        var bakery = Bakery(now: time, seed: 21)
        bakery.unlocked = 6
        bakery.served = 10
        bakery.localServed[District.palm.id] = 10
        bakery.visits[Regular.fox.id] = 10
        let order = try XCTUnwrap(bakery.box)
        XCTAssertNil(bakery.bonus(for: .box(order)))

        for treat in bakery.menu { bakery.plates[treat.id].stock = 2 }
        for _ in 0..<5 {
            guard let (from, to) = order.suggestedSwap(bakery.arrangement(order)) else { break }
            XCTAssertTrue(bakery.swap(from, to, in: order))
        }
        XCTAssertTrue(SavedGame(bakery: bakery).readable)
        XCTAssertTrue(bakery.ship(order, now: time))
        XCTAssertEqual(bakery.coins, 25 + order.reward)
        XCTAssertTrue(bakery.menu.allSatisfy { bakery.plates[$0.id].stock == 1 })
        XCTAssertNil(bakery.bonus(for: .box(bakery.pendingBox(at: .palm))))
        let bonus = try XCTUnwrap(bakery.bonus(for: .box(order)))
        assertCoinClaim(bonus, source: .box(order), amount: order.reward, in: &bakery)

        try finishShift(in: &bakery)
        XCTAssertTrue(bakery.newDay(.generous))
        XCTAssertNil(bakery.bonus(for: .box(order)))
    }

    func testVoyageRequiresActualSailingAndPreservesOriginalDeliveryAndPearl() throws {
        var bakery = Bakery(now: time, seed: 21)
        bakery.branches = 5
        bakery.unlocked = 6
        bakery.served = 24
        bakery.localServed[District.palace.id] = 24
        bakery.visits[Regular.fox.id] = 24
        XCTAssertTrue(bakery.travel(to: .palace, now: time))
        for treat in bakery.menu { bakery.plates[treat.id].stock = 1 }
        XCTAssertTrue(bakery.feast(now: time))
        XCTAssertTrue(bakery.launch(.lemon, now: time))

        let trip = Voyage.crumb
        let path = [12, 13, 9, 10, 14, 15, 11]
        XCTAssertTrue(bakery.recordRoute(path, for: trip))
        let beforeSail = bakery
        var inventedHistory = beforeSail
        inventedHistory.bonuses = [.voyage]
        XCTAssertFalse(SavedGame(bakery: inventedHistory).readable)
        let receipt = try XCTUnwrap(bakery.sail(trip, path: path, now: time))
        XCTAssertNil(beforeSail.bonus(for: .voyage(receipt)))
        XCTAssertTrue(receipt.first)
        XCTAssertTrue(receipt.newPearl)
        XCTAssertEqual(bakery.coins - beforeSail.coins, trip.pay + trip.bonus)
        XCTAssertEqual(bakery.port.completed[trip.id], path)
        XCTAssertTrue(bakery.port.foundPearl(trip))

        XCTAssertTrue(bakery.recordRoute(path, for: trip))
        let replay = try XCTUnwrap(bakery.sail(trip, path: path, now: time))
        XCTAssertEqual(replay.payout, 0)
        XCTAssertNil(bakery.bonus(for: .voyage(replay)))
        let bonus = try XCTUnwrap(bakery.bonus(for: .voyage(receipt)))
        assertCoinClaim(bonus, source: .voyage(receipt), amount: trip.pay + trip.bonus, in: &bakery)

        try finishShift(in: &bakery)
        XCTAssertTrue(bakery.newDay(.generous))
        XCTAssertNil(bakery.bonus(for: .voyage(receipt)))
    }

    func testDistrictChangeRejectsPendingClaimAndKeepsDailyLimitAcrossShops() throws {
        var bakery = Bakery(now: time, seed: 21)
        bakery.unlocked = 6
        bakery.served = 18
        bakery.localServed[District.palm.id] = 18
        bakery.visits[Regular.fox.id] = 18
        bakery.coins = 500
        let palm = try XCTUnwrap(bakery.bonus(for: .tips))
        XCTAssertTrue(bakery.travel(to: .rose, now: time))
        let rose = try XCTUnwrap(bakery.bonus(for: .tips))
        let before = bakery
        XCTAssertFalse(bakery.redeem(palm))
        XCTAssertEqual(bakery, before)

        assertCoinClaim(rose, source: .tips, amount: 60, in: &bakery)
        XCTAssertTrue(bakery.travel(to: .palm, now: time))
        XCTAssertNil(bakery.bonus(for: .tips))
        XCTAssertFalse(bakery.redeem(palm))
    }

    func testLegacySaveAndBackupMigrateAndPreserveTheClaimedDailySlot() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = SaveGame(folder: folder)
        var bakery = Bakery(now: time, seed: 21)
        _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: time))
        let legacy = SavedGame(bakery: bakery, version: 6, revision: 1)
        try disk.save(legacy)
        let (loadedLegacy, legacyStatus) = disk.load(now: time)
        XCTAssertEqual(legacyStatus, .clean)
        XCTAssertEqual(loadedLegacy, legacy)
        XCTAssertNil(loadedLegacy.bakery.bonuses)

        var restored = loadedLegacy.bakery
        let legacyData = try BakeryBackup(restored).encode()
        var envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: legacyData) as? [String: Any])
        envelope["version"] = 6
        let legacyBackup = try JSONSerialization.data(withJSONObject: envelope)
        XCTAssertEqual(try BakeryBackup.decode(legacyBackup).bakery, restored)

        let bonus = try XCTUnwrap(restored.bonus(for: .tips))
        assertCoinClaim(bonus, source: .tips, amount: 35, in: &restored)
        let upgraded = SavedGame(bakery: restored, revision: 2)
        XCTAssertEqual(upgraded.version, SavedGame.currentVersion)
        try disk.save(upgraded)
        let (reopened, status) = disk.load(now: time)
        XCTAssertEqual(status, .clean)
        XCTAssertEqual(reopened, upgraded)
        let data = try BakeryBackup(reopened.bakery).encode()
        var roundTrip = try BakeryBackup.decode(data).bakery
        XCTAssertEqual(roundTrip, restored)
        XCTAssertNil(roundTrip.bonus(for: .tips))
        XCTAssertFalse(roundTrip.redeem(bonus))
        XCTAssertEqual(roundTrip, restored)
    }

    func testRejectsInvalidBonusHistoryInSavesAndBackups() throws {
        var bakery = Bakery(now: time, seed: 21)
        XCTAssertTrue(SavedGame(bakery: bakery).readable)
        for history in [Set<BonusKind>(), [.tips], [.trays], [.closing], [.team], [.box], [.voyage]] {
            bakery.bonuses = history
            XCTAssertFalse(SavedGame(bakery: bakery).readable, "\(history)")
            XCTAssertThrowsError(try BakeryBackup(bakery)) {
                XCTAssertEqual($0 as? BakeryBackup.Failure, .invalid)
            }
        }
        bakery.bonuses = nil
        _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: time))
        let bonus = try XCTUnwrap(bakery.bonus(for: .tips))
        XCTAssertTrue(bakery.redeem(bonus))
        XCTAssertFalse(SavedGame(bakery: bakery, version: 6).readable)

        let data = try BakeryBackup(bakery).encode()
        var envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        envelope["version"] = 6
        let mismatched = try JSONSerialization.data(withJSONObject: envelope)
        XCTAssertThrowsError(try BakeryBackup.decode(mismatched)) {
            XCTAssertEqual($0 as? BakeryBackup.Failure, .invalid)
        }
    }

    private func finishShift(in bakery: inout Bakery) throws {
        while !bakery.awaitingChoice {
            for treat in bakery.available { bakery.plates[treat.id].stock = bakery.capacity }
            if bakery.orders[0].isRiddle && !bakery.orders[0].answered {
                XCTAssertTrue(bakery.solve(bakery.orders[0], with: bakery.orders[0].guest.favorite))
            }
            _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: time))
        }
    }

    private func assertCoinClaim(
        _ bonus: BakeryBonus, source: BonusSource, amount: Int, in bakery: inout Bakery,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(SavedGame(bakery: bakery).readable, file: file, line: line)
        XCTAssertEqual(bonus.kind, source.kind, file: file, line: line)
        XCTAssertEqual(bonus.coins, amount, file: file, line: line)
        var expected = bakery
        expected.coins += amount
        expected.earned += amount
        expected.dayIncome += amount
        expected.bonuses = (expected.bonuses ?? []).union([source.kind])
        XCTAssertTrue(bakery.redeem(bonus), file: file, line: line)
        XCTAssertEqual(bakery, expected, file: file, line: line)
        XCTAssertTrue(SavedGame(bakery: bakery).readable, file: file, line: line)
        XCTAssertNil(bakery.bonus(for: source), file: file, line: line)
        XCTAssertFalse(bakery.redeem(bonus), file: file, line: line)
        XCTAssertEqual(bakery, expected, file: file, line: line)
    }
}
