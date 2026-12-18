import Foundation
import XCTest
@testable import Honeydune

final class BakeryTests: XCTestCase {
    private let openingTime: TimeInterval = 10_000
    private let seed: UInt64 = 21

    func testFirstShiftServesTheStarterOrdersAndIgnoresStaleTaps() throws {
        var bakery = Bakery(now: openingTime, seed: seed)
        let startingOrders = bakery.orders
        XCTAssertEqual(bakery.coins, 25)
        XCTAssertEqual(bakery.day, 1)
        XCTAssertEqual(bakery.dayGoal, 8)
        XCTAssertEqual(startingOrders.map(\.guest), [.fox, .tabby, .rabbit])

        let firstSale = try XCTUnwrap(bakery.serve(startingOrders[0], now: openingTime))
        XCTAssertEqual(firstSale.coins, 8)
        XCTAssertFalse(firstSale.letter)
        XCTAssertFalse(firstSale.completedDay)
        XCTAssertEqual(bakery.plates[Treat.croissant.id].stock, 0)
        XCTAssertEqual(bakery.missing(bakery.orders[0]), [.croissant])

        let afterFirstSale = bakery
        XCTAssertNil(bakery.serve(startingOrders[0], now: openingTime))
        XCTAssertNil(bakery.serve(bakery.orders[0], now: openingTime))
        XCTAssertEqual(bakery, afterFirstSale)

        let secondSale = try XCTUnwrap(bakery.serve(startingOrders[1], now: openingTime))
        let thirdSale = try XCTUnwrap(bakery.serve(startingOrders[2], now: openingTime))
        XCTAssertEqual(secondSale.coins, 14)
        XCTAssertEqual(thirdSale.coins, 10)
        XCTAssertEqual(bakery.coins, 57)
        XCTAssertEqual(bakery.dayIncome, 32)
        XCTAssertEqual(bakery.served, 3)
        XCTAssertEqual(bakery.localServed[District.palm.id], 3)
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    func testIndependentBatchesFinishWithOrWithoutTheTimingBonus() throws {
        var bakery = Bakery(now: openingTime, seed: seed)
        XCTAssertTrue(bakery.start(.croissant, now: openingTime))
        XCTAssertTrue(bakery.start(.roll, now: openingTime))
        let croissant = try XCTUnwrap(bakery.plates[Treat.croissant.id].batch)
        let roll = try XCTUnwrap(bakery.plates[Treat.roll.id].batch)
        XCTAssertFalse(bakery.start(.croissant, now: openingTime + 0.1))
        XCTAssertEqual(bakery.plates[Treat.croissant.id].batch, croissant)
        XCTAssertEqual(bakery.collectPerfect(.croissant, now: openingTime), 0)

        let goldenTime = openingTime + croissant.duration * 0.7
        XCTAssertEqual(bakery.collectPerfect(.croissant, now: goldenTime), 4)
        XCTAssertEqual(bakery.collectPerfect(.croissant, now: goldenTime), 0)
        XCTAssertEqual(bakery.plates[Treat.croissant.id].stock, 3)
        XCTAssertNil(bakery.plates[Treat.croissant.id].batch)
        XCTAssertEqual(bakery.plates[Treat.roll.id].batch, roll)
        XCTAssertEqual(bakery.perfect, 1)
        XCTAssertEqual(bakery.dayPerfect, 1)

        XCTAssertEqual(bakery.collectPerfect(.roll, now: roll.finish), 0)
        XCTAssertEqual(bakery.settle(now: roll.finish), 0)
        XCTAssertEqual(bakery.settle(now: roll.finish), 0)
        XCTAssertNil(bakery.plates[Treat.roll.id].batch)
        XCTAssertEqual(bakery.plates[Treat.roll.id].stock, 3)
        XCTAssertEqual(bakery.batches, 2)
        XCTAssertEqual(bakery.coins, 29)
    }

    func testAFullPlateRejectsNewBatchesAndTheNextBatchFillsOnlyTheFreeSpace() throws {
        var bakery = Bakery(now: openingTime, seed: seed)
        var now = openingTime
        for _ in 0..<2 {
            XCTAssertTrue(bakery.start(.croissant, now: now))
            let batch = try XCTUnwrap(bakery.plates[Treat.croissant.id].batch)
            now = batch.finish
            bakery.settle(now: now)
        }
        XCTAssertEqual(bakery.capacity, 5)
        XCTAssertEqual(bakery.plates[Treat.croissant.id].stock, 5)
        XCTAssertFalse(bakery.start(.croissant, now: now))

        _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: now))
        XCTAssertEqual(bakery.plates[Treat.croissant.id].stock, 4)
        XCTAssertTrue(bakery.start(.croissant, now: now))
        let lastBatch = try XCTUnwrap(bakery.plates[Treat.croissant.id].batch)
        XCTAssertEqual(lastBatch.quantity, 1)
        bakery.settle(now: lastBatch.finish)
        XCTAssertEqual(bakery.plates[Treat.croissant.id].stock, 5)
        XCTAssertEqual(bakery.batches, 3)
    }

    func testClosingPaysOnceAndAppliesTheChosenPerkToTheNextDay() throws {
        var bakery = Bakery(now: openingTime, seed: seed)
        var now = openingTime
        XCTAssertFalse(bakery.newDay(.generous))
        for ticket in 1...8 {
            let sale = try serveNext(in: &bakery, now: &now, lane: (ticket - 1) % 3)
            XCTAssertEqual(sale.completedDay, ticket == 8)
        }
        XCTAssertTrue(bakery.awaitingChoice)
        XCTAssertNil(bakery.serve(bakery.orders[0], now: now))
        XCTAssertFalse(bakery.start(.croissant, now: now))
        XCTAssertFalse(bakery.newDay(.quick))

        let beforeClose = bakery
        XCTAssertTrue(bakery.newDay(.generous))
        XCTAssertEqual(bakery.coins - beforeClose.coins, 25)
        XCTAssertEqual(bakery.earned - beforeClose.earned, 25)
        XCTAssertEqual(bakery.special, .generous)
        XCTAssertEqual(bakery.quantity(.croissant), 3)
        XCTAssertEqual(bakery.day, 2)
        XCTAssertEqual(bakery.dayGoal, 12)
        XCTAssertEqual(bakery.dayIncome, 0)
        XCTAssertEqual(bakery.dayServed, 0)
        XCTAssertEqual(bakery.dayPerfect, 0)
        XCTAssertFalse(bakery.awaitingChoice)

        let afterClose = bakery
        XCTAssertFalse(bakery.newDay(.generous))
        XCTAssertEqual(bakery, afterClose)
        XCTAssertTrue(bakery.start(.croissant, now: now))
        XCTAssertEqual(bakery.plates[Treat.croissant.id].batch?.quantity, 3)
    }

    func testUpgradePurchasesChargeOnceAndApplyTheBenefit() {
        var bakery = Bakery(now: openingTime, seed: seed)
        let opening = bakery
        XCTAssertFalse(bakery.buy(.oven, now: openingTime))
        XCTAssertEqual(bakery, opening)

        // Give this unit test a budget to inspect purchases independently of campaign earnings.
        bakery.coins = 500
        XCTAssertTrue(bakery.buy(.oven, now: openingTime))
        XCTAssertEqual(bakery.coins, 435)
        XCTAssertEqual(bakery.level(.oven), 1)
        XCTAssertEqual(bakery.cost(.oven), 250)
        XCTAssertEqual(bakery.duration(.croissant), 2.816, accuracy: 0.001)
        XCTAssertTrue(bakery.buy(.trays, now: openingTime))
        XCTAssertEqual(bakery.capacity, 7)
        XCTAssertEqual(bakery.quantity(.croissant), 3)
        XCTAssertTrue(bakery.buy(.lanterns, now: openingTime))
        XCTAssertEqual(bakery.coins, 190)
        XCTAssertEqual(bakery.decorations, [.lanterns])
        XCTAssertNil(bakery.cost(.lanterns))
        let afterPurchases = bakery
        XCTAssertFalse(bakery.buy(.lanterns, now: openingTime))
        XCTAssertEqual(bakery, afterPurchases)
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    func testRecipesAndBranchesEnforceOrderMoneyAndLocalVisits() throws {
        var bakery = Bakery(now: openingTime, seed: seed)
        var now = openingTime
        XCTAssertTrue(bakery.canLearn(.tart))
        XCTAssertFalse(bakery.canLearn(.bun))
        XCTAssertFalse(bakery.start(.tart, now: now))
        XCTAssertFalse(bakery.learn(.tart))
        XCTAssertFalse(bakery.travel(to: .rose, now: now))

        bakery.coins = 750
        XCTAssertFalse(bakery.learn(.bun))
        XCTAssertFalse(bakery.canOpen(.rose))
        for ticket in 0..<17 {
            _ = try serveNext(in: &bakery, now: &now, lane: ticket % 3)
        }
        var withoutRecipes = bakery
        var sameTime = now
        _ = try serveNext(in: &withoutRecipes, now: &sameTime, lane: 2)
        XCTAssertEqual(withoutRecipes.localServed[District.palm.id], 18)
        XCTAssertFalse(withoutRecipes.canOpen(.rose))

        let beforeRecipes = bakery.coins
        XCTAssertTrue(bakery.learn(.tart))
        XCTAssertEqual(bakery.coins, beforeRecipes - 55)
        XCTAssertEqual(bakery.plates[Treat.tart.id].stock, 2)
        XCTAssertTrue(bakery.learn(.bun))
        XCTAssertEqual(bakery.coins, beforeRecipes - 175)
        XCTAssertEqual(bakery.plates[Treat.bun.id].stock, 2)
        XCTAssertTrue(bakery.available.contains(.bun))
        XCTAssertFalse(bakery.learn(.tart))
        XCTAssertEqual(bakery.localServed[District.palm.id], 17)
        XCTAssertFalse(bakery.canOpen(.rose))
        _ = try serveNext(in: &bakery, now: &now, lane: 2)
        XCTAssertTrue(bakery.canOpen(.rose))
        XCTAssertFalse(bakery.canOpen(.pier))

        bakery.coins = 379
        XCTAssertFalse(bakery.canOpen(.rose))
        XCTAssertFalse(bakery.travel(to: .rose, now: now))
        XCTAssertEqual(bakery.branches, 1)
    }

    func testAClueRequiresTheCorrectAnswerAndAwardsOneUnreadLetter() throws {
        var bakery = Bakery(now: openingTime, seed: seed)
        var now = openingTime
        for ticket in 0..<8 {
            _ = try serveNext(in: &bakery, now: &now, lane: ticket % 3)
        }
        XCTAssertTrue(bakery.newDay(.generous))
        for ticket in 0..<8 {
            if bakery.orders.contains(where: \.isRiddle) { break }
            _ = try serveNext(in: &bakery, now: &now, lane: ticket % 3)
        }
        let clue = try XCTUnwrap(bakery.orders.first(where: \.isRiddle))
        XCTAssertEqual(Set(clue.choices).count, 3)
        XCTAssertTrue(clue.choices.contains(clue.guest.favorite))
        let decoy = try XCTUnwrap(clue.choices.first { $0 != clue.guest.favorite })
        try stock(clue.treats, in: &bakery, now: &now)
        XCTAssertNil(bakery.serve(clue, now: now))
        XCTAssertFalse(bakery.solve(clue, with: decoy))
        XCTAssertTrue(bakery.solve(clue, with: clue.guest.favorite))

        let answered = try XCTUnwrap(bakery.orders.first { $0.id == clue.id })
        XCTAssertTrue(answered.answered)
        XCTAssertFalse(bakery.solve(answered, with: clue.guest.favorite))
        let sale = try XCTUnwrap(bakery.serve(answered, now: now))
        XCTAssertEqual(sale.coins, clue.guest.favorite.price + 20)
        XCTAssertTrue(sale.letter)
        XCTAssertEqual(bakery.letters, [clue.guest])
        XCTAssertEqual(bakery.unread, [clue.guest])

        XCTAssertNil(bakery.serve(answered, now: now))
        let regularOrder = Order(id: 0, guest: clue.guest, treats: [.milk])
        XCTAssertEqual(bakery.total(regularOrder), 13)
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    func testPassiveIncomeCapsAnAbsenceAndDoesNotPayTwiceForTheSameTime() {
        var bakery = Bakery(now: openingTime, seed: seed)
        bakery.coins = 500
        XCTAssertEqual(bakery.settle(now: openingTime + 60), 0)
        XCTAssertTrue(bakery.buy(.runner, now: openingTime + 60))
        XCTAssertEqual(bakery.passiveRate, 4)
        XCTAssertEqual(bakery.settle(now: openingTime + 119), 0)
        XCTAssertEqual(bakery.settle(now: openingTime + 180), 8)
        XCTAssertEqual(bakery.settle(now: openingTime + 180), 0)

        let returnTime = openingTime + 180 + 8 * 60 * 60
        XCTAssertEqual(bakery.settle(now: returnTime), 960)
        XCTAssertEqual(bakery.settle(now: returnTime), 0)
        XCTAssertEqual(bakery.settle(now: returnTime + 60), 4)
        XCTAssertEqual(bakery.earned, 972)
        XCTAssertEqual(bakery.coins, 1_092)
    }

    func testSaveGameRestoresPreferencesAndRecoversFromCorruption() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = SaveGame(folder: folder)
        var bakery = Bakery(now: openingTime, seed: seed)
        let (fresh, freshStatus) = disk.load(now: openingTime)
        XCTAssertEqual(freshStatus, .clean)
        XCTAssertEqual(fresh.preferences, Preferences())
        XCTAssertEqual(fresh.bakery.coins, 25)

        let preferences = Preferences(language: .ar, music: false, effects: false, haptics: false, gentleMotion: true)
        let first = SavedGame(bakery: bakery, preferences: preferences, revision: 1)
        try disk.save(first)
        _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: openingTime))
        XCTAssertTrue(bakery.start(.croissant, now: openingTime))
        let second = SavedGame(bakery: bakery, preferences: preferences, revision: 2)
        try disk.save(second)

        var invalid = second
        invalid.version = SavedGame.currentVersion + 1
        XCTAssertThrowsError(try disk.save(invalid))
        let (latest, latestStatus) = disk.load(now: openingTime + 10)
        XCTAssertEqual(latestStatus, .clean)
        XCTAssertEqual(latest, second)

        try Data("{broken".utf8).write(to: disk.url(0))
        let (backup, backupStatus) = disk.load(now: openingTime + 10)
        XCTAssertEqual(backupStatus, .recovered)
        XCTAssertEqual(backup, first)
        XCTAssertEqual(backup.preferences, preferences)

        try JSONEncoder().encode(invalid).write(to: disk.url(1))
        let (fallback, fallbackStatus) = disk.load(now: openingTime + 10)
        XCTAssertEqual(fallbackStatus, .newerVersion)
        XCTAssertTrue(fallback.valid)
        XCTAssertEqual(fallback.bakery.coins, 25)
        XCTAssertEqual(fallback.bakery.paidThrough, openingTime + 10)
        XCTAssertEqual(fallback.preferences, Preferences())
    }

    func testFullCampaignReachesAllFiveDistrictsAndHoldsThePicnicFromTheDefaultStart() throws {
        var bakery = Bakery(now: openingTime, seed: seed)
        var now = openingTime
        XCTAssertEqual(bakery.coins, 25)
        XCTAssertTrue(SavedGame(bakery: bakery).valid)

        for destination in District.allCases.dropFirst() {
            let origin = bakery.district
            for ticket in 0..<220 {
                beginNextDayIfNeeded(in: &bakery)
                if bakery.unlocked == 4 && bakery.coins >= Treat.tart.cost {
                    XCTAssertTrue(bakery.learn(.tart))
                }
                if bakery.unlocked == 5 && bakery.coins >= Treat.bun.cost {
                    XCTAssertTrue(bakery.learn(.bun))
                }
                if bakery.canOpen(destination) && !bakery.orders.contains(where: \.isRiddle) { break }
                _ = try serveNext(in: &bakery, now: &now, lane: ticket % 3)
            }

            let beforeOpening = bakery.coins
            guard bakery.travel(to: destination, now: now) else {
                XCTFail("Could not open \(destination) after \(bakery.localServed[origin.id]) local sales with \(beforeOpening) coins")
                return
            }
            XCTAssertEqual(bakery.district, destination)
            XCTAssertEqual(bakery.branches, destination.id + 1)
            XCTAssertGreaterThanOrEqual(bakery.localServed[origin.id], destination.visits)
            XCTAssertEqual(bakery.coins, beforeOpening - destination.price)
            XCTAssertTrue(bakery.available.contains(destination.specialty))
            XCTAssertTrue(SavedGame(bakery: bakery).valid)
        }

        XCTAssertEqual(bakery.district, .palace)
        XCTAssertEqual(bakery.branches, 5)
        XCTAssertFalse(bakery.feast())
        for ticket in 0..<24 {
            _ = try serveNext(in: &bakery, now: &now, lane: ticket % 3)
        }
        beginNextDayIfNeeded(in: &bakery)
        XCTAssertTrue(bakery.feastReady)
        try stock(bakery.menu, in: &bakery, now: &now)
        let beforePicnic = bakery
        XCTAssertTrue(bakery.feast())
        XCTAssertTrue(bakery.crowned)
        XCTAssertEqual(bakery.coins - beforePicnic.coins, 2_000)
        for treat in bakery.menu {
            XCTAssertEqual(bakery.plates[treat.id].stock, beforePicnic.plates[treat.id].stock - 1)
        }
        let afterPicnic = bakery
        XCTAssertFalse(bakery.feast())
        XCTAssertEqual(bakery, afterPicnic)
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    private func beginNextDayIfNeeded(in bakery: inout Bakery) {
        guard bakery.awaitingChoice else { return }
        XCTAssertTrue(bakery.newDay(bakery.dailyOptions[0]))
        XCTAssertTrue(SavedGame(bakery: bakery).valid, "Invalid save at the start of day \(bakery.day)")
    }

    private func stock(_ treats: [Treat], in bakery: inout Bakery, now: inout TimeInterval) throws {
        var readyTime = now
        for treat in treats where bakery.plates[treat.id].stock == 0 {
            if bakery.plates[treat.id].batch == nil {
                XCTAssertTrue(bakery.start(treat, now: now), "Could not start a batch of \(treat)")
            }
            let batch = try XCTUnwrap(bakery.plates[treat.id].batch)
            readyTime = max(readyTime, batch.finish)
        }
        now = readyTime
        bakery.settle(now: now)
    }

    private func serveNext(in bakery: inout Bakery, now: inout TimeInterval, lane: Int) throws -> Sale {
        beginNextDayIfNeeded(in: &bakery)
        let selectedLane = bakery.orders.firstIndex(where: \.isRiddle) ?? lane
        var order = bakery.orders[selectedLane]
        if order.isRiddle && !order.answered {
            XCTAssertTrue(bakery.solve(order, with: order.guest.favorite))
            order = bakery.orders[selectedLane]
        }
        try stock(order.treats, in: &bakery, now: &now)
        let sale = try XCTUnwrap(bakery.serve(order, now: now), "Could not serve ticket \(order.id) in \(bakery.district) on day \(bakery.day)")
        XCTAssertTrue(SavedGame(bakery: bakery).valid, "Invalid save after serving ticket \(order.id) in \(bakery.district)")
        return sale
    }
}
