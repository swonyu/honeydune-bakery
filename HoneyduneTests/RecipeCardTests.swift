import XCTest
@testable import Honeydune

final class RecipeCardTests: XCTestCase {
    func testDistantSpecialtyPreviewMatchesAFullBatchOnArrival() throws {
        var book = Bakery(now: 1, seed: 7)
        book.unlocked = 6
        book.branches = 5
        book.levels[Upgrade.trays.id] = 1
        book.levels[Upgrade.oven.id] = 1
        book.special = .generous
        for place in District.allCases {
            let food = place.specialty
            let count = book.quantity(food, at: place)
            let seconds = book.duration(food)
            XCTAssertEqual(count, place == .pier ? 5 : 4)
            var arrived = book
            arrived.district = place
            XCTAssertTrue(arrived.start(food, now: 1))
            let batch = try XCTUnwrap(arrived.plates[food.id].batch)
            XCTAssertEqual(batch.quantity, count)
            XCTAssertEqual(batch.duration, seconds)
        }
        XCTAssertEqual(book.district, .palm)
        XCTAssertEqual(book.quantity(.milk), 4)
        XCTAssertEqual(book.quantity(.milk, at: .pier), 5)
        XCTAssertEqual(book.quantity(.croissant, at: .pier), 4)
    }

    func testLearningIncludesTwoServingsEvenWithLargerBatches() {
        var bakery = Bakery(now: 1, seed: 7)
        bakery.special = .generous
        bakery.levels[Upgrade.trays.id] = 1
        bakery.coins = Treat.tart.cost + Treat.bun.cost
        let before = bakery
        XCTAssertFalse(bakery.learn(.bun))
        XCTAssertEqual(bakery, before)
        for food in [Treat.tart, .bun] {
            XCTAssertTrue(bakery.learn(food))
            XCTAssertEqual(bakery.plates[food.id].stock, 2)
            XCTAssertEqual(bakery.quantity(food), 4)
            let after = bakery
            XCTAssertFalse(bakery.learn(food))
            XCTAssertEqual(bakery, after)
        }
        XCTAssertEqual(bakery.coins, 0)
    }
}
