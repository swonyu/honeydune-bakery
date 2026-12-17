import XCTest
@testable import Honeydune

final class CraftAndContinuity: XCTestCase {
    let start = 120_000.0

    func testAllRequestsCanBeStampedAndPaidOnlyOnce() throws {
        var game = Bakery(now: start, seed: 39)
        var total = game.coins
        XCTAssertEqual(Regular.allCases.count, CookiePattern.allCases.count)
        for guest in Regular.allCases {
            var design = Cookie()
            XCTAssertFalse(design.matches(guest.pattern))
            XCTAssertTrue(design.stamp(guest.pattern, in: .cocoa))
            XCTAssertTrue(design.matches(guest.pattern))
            XCTAssertFalse(guest.pattern.dots.isEmpty)
            XCTAssertTrue(design.isValid)
            XCTAssertNil(game.deliver(design, for: guest))
            XCTAssertFalse(game.keepDraft(design, for: guest))
            game.letters.insert(guest)
            XCTAssertTrue(game.openRequests.contains(guest))
            XCTAssertTrue(game.keepDraft(design, for: guest))
            XCTAssertEqual(game.album.draft(for: guest), design)
            XCTAssertNil(game.album.cookie(for: guest))
            total += guest.commission
            XCTAssertEqual(game.deliver(design, for: guest), guest.commission)
            XCTAssertEqual(game.coins, total)
            XCTAssertEqual(game.deliver(design, for: guest), 0)
            XCTAssertEqual(game.coins, total)
            XCTAssertNil(game.album.draft(for: guest))
            XCTAssertFalse(game.openRequests.contains(guest))
        }
        XCTAssertEqual(game.album.gifts, 9)
        XCTAssertEqual(game.earned, total - 25)
        XCTAssertTrue(game.openRequests.isEmpty)
        XCTAssertTrue(SavedGame(bakery: game).valid)
        let bytes = try JSONEncoder().encode(game)
        XCTAssertLessThan(bytes.count, 32_768)
        XCTAssertEqual(try JSONDecoder().decode(Bakery.self, from: bytes), game)
    }

    func testDrawnCornersAndFastSwipesFillTheGuideByDistance() {
        let star = CookiePattern.star
        let trace = star.lines.flatMap { $0 }
        var c = Cookie()
        c.ribbons.append(Ribbon(color: .mint, points: [.center]))
        XCTAssertFalse(c.matches(star))
        c.ribbons.append(Ribbon(color: .mint, points: trace))
        XCTAssertTrue(c.matches(star))
        c.ribbons[1].points = trace.map { Crumb($0.x + 0.009, $0.y - 0.016) }
        XCTAssertTrue(c.matches(star), "Minor finger wobble must be allowed")
        let a = Crumb(0.28, 0.55), b = Crumb(0.78, 0.55)
        let line = Ribbon(color: .vanilla, points: [a, b])
        XCTAssertTrue(line.touches(Crumb(0.5, 0.55)))
        XCTAssertFalse(line.touches(Crumb(0.5, 0.72)))
    }

    func testNoOffCookiePointsOrOversizedDesignsCanEnterSave() throws {
        var game = Bakery(now: start)
        let bad = Cookie(ribbons: [Ribbon(color: .berry, points: [Crumb(0.98, 0.96)])])
        XCTAssertFalse(game.keepDraft(bad, for: nil))
        XCTAssertNil(game.deliver(bad, for: nil))
        XCTAssertFalse(game.keepDraft(Cookie(ribbons: [Ribbon(color: .mint, points: [])]), for: nil))
        XCTAssertNil(game.deliver(Cookie(), for: nil))
        let corner = Crumb(-4.4, 8.5).projectedOntoCookie()
        XCTAssertTrue(corner.onCookie)
        let tooLarge = Cookie(ribbons: [Ribbon(color: .mint, points: Array(repeating: .center, count: Cookie.maxPoints + 1))])
        XCTAssertFalse(game.keepDraft(tooLarge, for: nil))
        let odd = try JSONDecoder().decode(Crumb.self, from: Data("4294967295".utf8))
        XCTAssertFalse(odd.onCookie)
        var full = Cookie(ribbons: Array(repeating: Ribbon(color: .berry, points: [corner]), count: Cookie.maxRibbons))
        XCTAssertTrue(full.isFull)
        XCTAssertFalse(full.stamp(.palm, in: .vanilla))
        XCTAssertEqual(game.deliver(full, for: nil), 0)
        XCTAssertEqual(game.album.gifts, 0)
        XCTAssertEqual(game.album.signature, full)
        XCTAssertTrue(game.keepDraft(Cookie(), for: nil))
        XCTAssertEqual(game.album.signature, full, "Editing does not replace the displayed sign until installation")
        XCTAssertEqual(game.album.draft(for: nil), Cookie())
    }

    func testSwitchingBakeriesPreservesSolvedSpecialtyOrderAndStock() throws {
        var game = Bakery(now: start, seed: 193)
        game.unlocked = 6
        game.branches = 3
        game.district = .rose
        game.orders[0] = Order(id: 0, guest: .hedgehog, treats: [.macaron], isRiddle: true)
        XCTAssertTrue(game.solve(game.orders[0], with: .macaron))
        XCTAssertTrue(game.start(.macaron, now: start))
        let before = game.orders
        XCTAssertTrue(game.travel(to: .pier, now: start))
        XCTAssertEqual(game.waiting?[District.rose.id], before)
        XCTAssertEqual(game.orders.first?.treats, [.lemonade])
        XCTAssertFalse(game.orders.contains(where: { $0.treats.contains(.macaron) }))
        let pier = game.orders
        game.settle(now: start + 20)
        let slot = SavedGame(bakery: game)
        XCTAssertTrue(slot.valid)
        let data = try JSONEncoder().encode(slot)
        game = try JSONDecoder().decode(SavedGame.self, from: data).bakery
        XCTAssertTrue(game.travel(to: .rose, now: start + 21))
        XCTAssertEqual(game.orders, before)
        let served = try XCTUnwrap(game.serve(game.orders[0], now: start + 22))
        XCTAssertTrue(served.letter)
        XCTAssertTrue(game.travel(to: .pier, now: start + 23))
        XCTAssertEqual(game.orders, pier)
        XCTAssertTrue(SavedGame(bakery: game).valid)
    }

    func testClockCorrectionDoesNotRepeatAWindfallOrFreezeSubsequentMinutes() {
        var game = Bakery(now: start)
        game.levels[Upgrade.runner.id] = 1
        let later = start + 2 * 86_400
        XCTAssertEqual(game.settle(now: later), 4 * 240)
        XCTAssertEqual(game.settle(now: start), 0)
        XCTAssertTrue(SavedGame(bakery: game).valid)
        XCTAssertEqual(game.settle(now: start + 59), 0)
        XCTAssertEqual(game.settle(now: start + 60), 4)
        XCTAssertEqual(game.settle(now: later), 0)
        XCTAssertNil(game.previousClock)
        XCTAssertEqual(game.settle(now: later + 60), 4)
        XCTAssertEqual(game.earned, 968)
        XCTAssertTrue(SavedGame(bakery: game).valid)
    }

    func testPicnicWaitsForDayCloseAndBakerRefillsAfterHosting() {
        var game = Bakery(now: start)
        game.branches = 5
        game.unlocked = 6
        game.district = .palace
        game.localServed[4] = 24
        game.served = 24
        game.visits[0] = 24
        game.dayServed = game.dayGoal
        game.levels[Upgrade.baker.id] = 1
        for food in game.menu { game.plates[food.id].stock = 1 }
        XCTAssertFalse(game.feastReady)
        XCTAssertFalse(game.feast(now: start))
        XCTAssertTrue(game.newDay(.tips))
        XCTAssertTrue(game.feastReady)
        XCTAssertTrue(game.feast(now: start))
        for food in game.menu {
            XCTAssertEqual(game.plates[food.id].stock, 0)
            XCTAssertEqual(game.plates[food.id].batch?.start, start)
        }
        game.settle(now: start + 9)
        XCTAssertTrue(game.menu.allSatisfy { game.plates[$0.id].stock == 2 })
        XCTAssertTrue(SavedGame(bakery: game).valid)
    }
}

