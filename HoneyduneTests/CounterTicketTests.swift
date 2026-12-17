import XCTest
import UIKit
@testable import Honeydune

final class CounterTicketTests: XCTestCase {
    private let now = 650_000.0

    func testMixedOrderAsksForPrepUntilEveryMissingPlateIsCooking() {
        var game = Bakery(now: now, seed: 51)
        let order = Order(id: 41, guest: .pup, treats: [.croissant, .karak, .roll])
        game.plates[Treat.croissant.id].stock = 0
        game.plates[Treat.karak.id].stock = 0
        XCTAssertEqual(game.state(of: order), .needsPrep)
        XCTAssertTrue(game.start(.croissant, now: now))
        XCTAssertEqual(game.state(of: order), .needsPrep)
        XCTAssertTrue(game.start(.karak, now: now))
        XCTAssertEqual(game.state(of: order), .preparing)
        game.settle(now: now + 3.4)
        XCTAssertEqual(game.missing(order), [.karak])
        XCTAssertEqual(game.state(of: order), .preparing)
        game.settle(now: now + 4)
        XCTAssertEqual(game.state(of: order), .ready)
    }

    func testToppingUpAPlateDoesntBlockSellingItsLastPastry() throws {
        var game = Bakery(now: now, seed: 67)
        let ticket = game.orders[0]
        XCTAssertTrue(game.start(.croissant, now: now))
        XCTAssertEqual(game.state(of: ticket), .ready)
        let price = game.total(ticket)
        let sale = try XCTUnwrap(game.serve(ticket, now: now + 0.1))
        XCTAssertEqual(sale.coins, price)
        XCTAssertEqual(game.coins, 25 + price)
        XCTAssertEqual(game.state(of: game.orders[0]), .preparing)
        XCTAssertNil(game.serve(ticket, now: now + 0.2))
        XCTAssertEqual(game.coins, 25 + price)
        game.settle(now: now + 6)
        XCTAssertEqual(game.state(of: game.orders[0]), .ready)
    }

    func testUnansweredMysteryRemainsHiddenAcrossStockStates() {
        var game = Bakery(now: now, seed: 14)
        let order = Order(id: 24, guest: .tabby, treats: [.karak], isRiddle: true)
        game.orders[1] = order
        XCTAssertEqual(game.state(of: order), .mystery)
        XCTAssertNil(game.serve(order, now: now))
        game.plates[Treat.karak.id].stock = 0
        XCTAssertEqual(game.state(of: order), .mystery)
        XCTAssertTrue(game.start(.karak, now: now))
        XCTAssertEqual(game.state(of: order), .mystery)
        XCTAssertFalse(game.solve(order, with: .milk))
        XCTAssertEqual(game.state(of: game.orders[1]), .mystery)
        XCTAssertTrue(game.solve(order, with: .karak))
        XCTAssertEqual(game.state(of: game.orders[1]), .preparing)
        game.settle(now: now + 4)
        XCTAssertEqual(game.state(of: game.orders[1]), .ready)
    }

    @MainActor func testGameHasEveryPoseAndDishAtPlayableResolution() throws {
        for item in Regular.allCases {
            XCTAssertEqual(Set([item.art, item.pastime, item.eager, item.happy]).count, 4)
            for name in [item.art, item.pastime, item.eager, item.happy] {
                let image = try XCTUnwrap(UIImage(named: name)?.cgImage, "Missing \(name)")
                XCTAssertGreaterThanOrEqual(max(image.width, image.height), 370, name)
                XCTAssertGreaterThanOrEqual(min(image.width, image.height), 268, name)
            }
        }
        for item in Treat.allCases {
            XCTAssertNotNil(UIImage(named: item.art))
        }
    }
}
