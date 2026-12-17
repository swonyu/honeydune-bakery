import XCTest
@testable import Honeydune

final class VoyageTests: XCTestCase {
    private let time: TimeInterval = 400_000
    private let plainCrumb = [12, 13, 14, 15, 11]
    private let pearlCrumb = [12, 13, 9, 10, 14, 15, 11]

    private func bakeryReadyForHarbor() -> Bakery {
        var game = Bakery(now: time, seed: 27)
        game.branches = 5
        game.unlocked = 6
        game.localServed[District.palace.id] = 24
        game.visits[Regular.fox.id] = 24
        game.served = 24
        game.coins = 10_000
        game.crowned = true
        return game
    }

    func testLogbookManifestsMatchTheCharts() throws {
        let trips = Voyage.allCases
        XCTAssertEqual(trips.count, 15)
        XCTAssertEqual(LagoonPuzzle.all.count, trips.count)
        XCTAssertEqual(Set(trips.map { $0.title.english }).count, trips.count)
        XCTAssertEqual(trips.map { $0.deliveries.count }, [
            1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3
        ])
        for trip in trips {
            let chart = trip.puzzle
            let deliveries = trip.deliveries
            let stops = [chart.start, chart.finish, chart.pearl]
                + deliveries.map(\.pickup) + deliveries.map(\.guest)
            XCTAssertEqual(trip.manifest.count, chart.pairs.count, "Voyage \(trip.number)")
            XCTAssertEqual(deliveries.map(\.pickup), chart.pairs.map(\.pickup))
            XCTAssertEqual(deliveries.map(\.guest), chart.pairs.map(\.guest))
            XCTAssertEqual(Set(deliveries.map(\.food)).count, deliveries.count)
            XCTAssertEqual(Set(deliveries.map(\.customer)).count, deliveries.count)
            XCTAssertEqual(Set(stops).count, stops.count)
            XCTAssertTrue(stops.allSatisfy { (0..<(chart.n * chart.n)).contains($0) })
            XCTAssertTrue(chart.reefs.isDisjoint(with: stops))
            XCTAssertFalse(trip.log.english.isEmpty)
        }
        let firstOrder = try XCTUnwrap(Voyage.crumb.deliveries.first)
        XCTAssertEqual(firstOrder.customer, .fox)
        XCTAssertEqual(firstOrder.food, .croissant)
        XCTAssertEqual(Voyage.fountain.deliveries.map(\.customer), [.tabby, .kitten, .fox])
        XCTAssertEqual(Voyage.fountain.deliveries.map(\.food), [.karak, .tart, .croissant])
    }

    func testIllegalCrossingsAndHintThatRewindsADeadEnd() {
        let chart = Voyage.crumb.puzzle
        let illegal: [[Int]] = [
            [], [13], [12, 8, 4], [12, 8, 5], [12, 13, 12],
            [12, 13, 9, 10, 6, 7, 8], [12, 8, 9, 10, 14],
            [12, 8, 9, 10, 11], plainCrumb + [7]
        ]
        for route in illegal {
            XCTAssertFalse(chart.accepts(route), "\(route)")
        }
        XCTAssertFalse(chart.canAdd(14, to: [12, 8, 9, 10]))
        XCTAssertTrue(chart.canAdd(14, to: [12, 13]))
        XCTAssertFalse(chart.canAdd(7, to: plainCrumb))
        XCTAssertTrue(chart.completed(plainCrumb))

        let deadEnd = [12, 8, 9, 10, 6, 5]
        XCTAssertTrue(chart.accepts(deadEnd))
        let hint = chart.suggestedRoute(extending: deadEnd, pearl: true)
        XCTAssertTrue(chart.completed(hint))
        XCTAssertEqual(Array(hint.prefix(4)), [12, 8, 9, 13])
        XCTAssertTrue(hint.contains(chart.pearl))
        XCTAssertEqual(chart.suggestedRoute(extending: plainCrumb, pearl: false), plainCrumb)
    }

    func testHarborRequiresThePalaceFeastAnOpenDayAndEnoughCoins() {
        var game = bakeryReadyForHarbor()
        game.crowned = false
        XCTAssertFalse(game.launch(.lemon, now: time))
        XCTAssertTrue(game.travel(to: .palace, now: time))
        for food in game.menu { game.plates[food.id].stock = 1 }
        XCTAssertTrue(game.feast(now: time))
        game.dayServed = game.dayGoal
        XCTAssertFalse(game.launch(.lemon, now: time))
        XCTAssertTrue(game.newDay(.tips))
        game.coins = Vessel.lemon.price - 1
        XCTAssertFalse(game.launch(.lemon, now: time))
        XCTAssertNil(game.harbor)
        game.coins += 1
        XCTAssertTrue(game.launch(.lemon, now: time))
        XCTAssertEqual(game.coins, 0)
        XCTAssertEqual(game.port.currentBoat, .lemon)
        XCTAssertEqual(game.port.nextTrip, .crumb)
        XCTAssertTrue(SavedGame(bakery: game).readable)
    }

    func testEveryVoyagePaysForTheDeliveryAndItsOptionalPearlInOrder() throws {
        var game = bakeryReadyForHarbor()
        let baseRate = game.passiveRate
        XCTAssertFalse(game.recordRoute(plainCrumb, for: .crumb))
        XCTAssertFalse(game.launch(.dhow, now: time))
        for boat in Vessel.allCases {
            XCTAssertEqual(game.port.nextBoat, boat)
            let priorCoins = game.coins
            XCTAssertTrue(game.launch(boat, now: time))
            XCTAssertEqual(game.coins, priorCoins - boat.price)
            XCTAssertNil(game.port.nextBoat)
            for trip in Voyage.allCases.filter({ $0.vessel == boat }) {
                let label = "Voyage \(trip.number)"
                let puzzle = trip.puzzle
                XCTAssertEqual(game.port.nextTrip, trip, label)
                XCTAssertEqual(game.port.path(for: trip), [puzzle.start], label)
                if let locked = trip.next {
                    XCTAssertFalse(game.recordRoute([locked.puzzle.start], for: locked), label)
                }

                let withoutPearl = LagoonPuzzle(
                    n: puzzle.n, start: puzzle.start, finish: puzzle.finish,
                    reefs: puzzle.reefs.union([puzzle.pearl]), pearl: puzzle.pearl, pairs: puzzle.pairs
                )
                let plain = withoutPearl.suggestedRoute(extending: [puzzle.start], pearl: false)
                XCTAssertFalse(plain.contains(puzzle.pearl), label)
                XCTAssertTrue(game.recordRoute(plain, for: trip), label)
                let delivery = try XCTUnwrap(game.sail(trip, path: plain, now: time), label)
                XCTAssertTrue(delivery.first, label)
                XCTAssertFalse(delivery.newPearl, label)
                XCTAssertEqual(delivery.payout, trip.pay, label)
                XCTAssertEqual(game.passiveRate, baseRate + trip.number, label)
                XCTAssertEqual(game.port.finished, trip.number, label)
                XCTAssertEqual(game.port.pearls, trip.number - 1, label)
                XCTAssertEqual(game.port.seenFountain, trip == .fountain, label)
                XCTAssertFalse(game.port.necklace, label)

                let detour = puzzle.suggestedRoute(extending: plain, pearl: true)
                XCTAssertTrue(detour.contains(puzzle.pearl), label)
                XCTAssertTrue(game.recordRoute(detour, for: trip), label)
                let pearl = try XCTUnwrap(game.sail(trip, path: detour, now: time), label)
                XCTAssertFalse(pearl.first, label)
                XCTAssertTrue(pearl.newPearl, label)
                XCTAssertEqual(pearl.payout, trip.bonus, label)
                XCTAssertEqual(pearl.necklace, trip == .fountain, label)
                XCTAssertEqual(game.port.pearls, trip.number, label)
                XCTAssertEqual(game.passiveRate, baseRate + trip.number, label)
                XCTAssertNil(game.port.drafts[trip.id], label)
                XCTAssertTrue(SavedGame(bakery: game).valid, label)
            }
        }
        XCTAssertTrue(game.port.necklace)
        XCTAssertTrue(game.port.seenFountain)
        XCTAssertNil(game.port.nextTrip)
        XCTAssertNil(game.port.nextBoat)
    }

    func testCommitSettlesAtTheOldRateAndPaysEachPrizeOnlyOnce() throws {
        var game = bakeryReadyForHarbor()
        let trip = Voyage.crumb
        let baseRate = game.passiveRate
        let longPlain = [12, 13, 14, 10, 6, 7, 11]
        let longPearl = [12, 13, 9, 5, 6, 10, 14, 15, 11]
        XCTAssertTrue(game.launch(.lemon, now: time))
        let postLaunch = game.coins
        XCTAssertTrue(game.recordRoute(plainCrumb, for: trip))
        XCTAssertTrue(game.recordRoute(longPlain, for: trip))
        XCTAssertEqual(game.passiveRate, baseRate)
        let pending = game
        XCTAssertNil(game.sail(trip, path: plainCrumb, now: time + 125))
        XCTAssertEqual(game, pending)

        let first = try XCTUnwrap(game.sail(trip, path: longPlain, now: time + 125))
        XCTAssertEqual(first.payout, 150)
        XCTAssertEqual(game.coins, postLaunch + 2 * baseRate + 150)
        XCTAssertEqual(game.paidThrough, time + 120)
        XCTAssertEqual(game.passiveRate, baseRate + 1)
        let paid = game
        XCTAssertNil(game.sail(trip, path: longPlain, now: time + 180))
        XCTAssertEqual(game, paid)
        XCTAssertEqual(game.settle(now: time + 180), baseRate + 1)

        for (path, payout, betterChart) in [
            (plainCrumb, 0, true), (longPearl, 60, false),
            (pearlCrumb, 0, true), (plainCrumb, 0, false)
        ] {
            let before = game
            XCTAssertTrue(game.recordRoute(path, for: trip))
            let receipt = try XCTUnwrap(game.sail(trip, path: path, now: time + 180))
            XCTAssertEqual(receipt.payout, payout)
            XCTAssertEqual(receipt.betterChart, betterChart)
            XCTAssertEqual(game.coins, before.coins + payout)
            XCTAssertEqual(game.earned, before.earned + payout)
            XCTAssertEqual(game.dayIncome, before.dayIncome + payout)
        }
        XCTAssertEqual(game.port.completed[trip.id], pearlCrumb)
        XCTAssertEqual(game.port.finished, 1)
        XCTAssertEqual(game.port.pearls, 1)
    }

    func testVoyageBackupRestoresDraftAndPaymentAndRejectsMalformedHarbors() throws {
        var game = bakeryReadyForHarbor()
        XCTAssertTrue(game.launch(.lemon, now: time))
        XCTAssertTrue(game.recordRoute(pearlCrumb, for: .crumb))
        XCTAssertNotNil(game.sail(.crumb, path: pearlCrumb, now: time))
        let clockDraft = [0, 1, 5]
        XCTAssertTrue(game.recordRoute(clockDraft, for: .clocks))
        let goodBackup = try BakeryBackup(game).encode()
        var restored = try BakeryBackup.decode(goodBackup).bakery
        XCTAssertEqual(restored, game)
        XCTAssertEqual(restored.port.path(for: .clocks), clockDraft)
        XCTAssertNil(restored.sail(.crumb, path: pearlCrumb, now: time))
        XCTAssertTrue(restored.recordRoute(pearlCrumb, for: .crumb))
        XCTAssertEqual(restored.sail(.crumb, path: pearlCrumb, now: time)?.payout, 0)
        XCTAssertEqual(restored.coins, game.coins)

        let invalidHarbors = [
            Harbor(fleet: 0, completed: game.port.completed),
            Harbor(fleet: 2, completed: game.port.completed),
            Harbor(fleet: 1, completed: [Voyage.clocks.id: pearlCrumb]),
            Harbor(fleet: 1, completed: [Voyage.crumb.id: [12, 8]]),
            Harbor(fleet: 1, completed: game.port.completed, drafts: [Voyage.detour.id: [3, 7]]),
            Harbor(fleet: 1, completed: game.port.completed, drafts: [Voyage.clocks.id: [0, 6]])
        ]
        let folder = FileManager.default.temporaryDirectory.appending(path: "Honeydune-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let disk = SaveGame(folder: folder)
        let goodSave = SavedGame(bakery: game, revision: 1)
        try disk.save(goodSave)
        XCTAssertEqual(disk.load(now: time).0, goodSave)

        var envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: goodBackup) as? [String: Any])
        for harbor in invalidHarbors {
            var badGame = game
            badGame.harbor = harbor
            let badSave = SavedGame(bakery: badGame, revision: 2)
            XCTAssertFalse(badSave.readable)
            XCTAssertThrowsError(try disk.save(badSave))
            try JSONEncoder().encode(badSave).write(to: disk.url(0))
            let recovery = disk.load(now: time)
            XCTAssertEqual(recovery.1, .recovered)
            XCTAssertEqual(recovery.0, goodSave)

            let bakeryData = try JSONEncoder().encode(badGame)
            envelope["bakery"] = try JSONSerialization.jsonObject(with: bakeryData)
            let tampered = try JSONSerialization.data(withJSONObject: envelope)
            XCTAssertThrowsError(try BakeryBackup.decode(tampered)) {
                XCTAssertEqual($0 as? BakeryBackup.Failure, .invalid)
            }
        }
    }

    func testVersionsOneThroughThreeRemainReadableWithoutHarborData() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Honeydune-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let disk = SaveGame(folder: folder)
        for version in 1...3 {
            var game = bakeryReadyForHarbor()
            if version == 3 { game.stand = CookieStand() }
            let legacy = SavedGame(bakery: game, version: version, revision: version)
            try disk.save(legacy)
            let loaded = disk.load(now: time)
            XCTAssertEqual(loaded.1, .clean)
            XCTAssertEqual(loaded.0, legacy)
            XCTAssertNil(loaded.0.bakery.harbor)
            XCTAssertEqual(loaded.0.bakery.port.nextBoat, .lemon)

            let data = try BakeryBackup(game).encode()
            var envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            envelope["version"] = version
            let legacyBackup = try JSONSerialization.data(withJSONObject: envelope)
            XCTAssertEqual(try BakeryBackup.decode(legacyBackup).bakery, game)

            XCTAssertTrue(game.launch(.lemon, now: time))
            XCTAssertFalse(SavedGame(bakery: game, version: version).valid)
            XCTAssertTrue(SavedGame(bakery: game).valid)
        }
    }
}
