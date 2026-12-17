import XCTest
@testable import Honeydune

final class PackingTests: XCTestCase {
    private func permutations(_ treats: [Treat]) -> [[Treat]] {
        guard treats.count > 1 else { return [treats] }
        return treats.flatMap { first in
            permutations(treats.filter { $0 != first }).map { [first] + $0 }
        }
    }

    func testEveryStoryBoxHasOneUniqueSolutionAndUsefulHints() {
        var labels = Set<String>()
        for site in District.allCases {
            let ways = permutations(site.menu)
            XCTAssertEqual(ways.count, 720)
            for n in 0..<3 {
                let order = BoxOrder(district: site, number: n)
                let goal = order.target, rules = order.rules
                XCTAssertTrue(labels.insert(order.title.english).inserted)
                XCTAssertEqual(Set(order.initial), Set(site.menu))
                XCTAssertFalse(order.solved(order.initial))
                XCTAssertEqual(rules.count, 4)
                var winners = 0
                for arrangement in ways {
                    let valid = rules.allSatisfy { $0.satisfied(arrangement, goal: goal) }
                    XCTAssertEqual(valid, order.solved(arrangement))
                    if valid { winners += 1 }
                    var board = arrangement
                    for _ in 0..<5 {
                        guard let (i, j) = order.suggestedSwap(board) else { break }
                        board.swapAt(i, j)
                    }
                    XCTAssertEqual(board, goal)
                    XCTAssertNil(order.suggestedSwap(board))
                }
                XCTAssertEqual(winners, 1)
            }
        }
        XCTAssertEqual(labels.count, 15)
    }

    func testBoxesRespectGatesPreserveLayoutAndConsumeOneOfEverything() throws {
        var game = Bakery(now: 1_000.0)
        XCTAssertNil(game.box)
        game.unlocked = 6
        XCTAssertNil(game.box)
        game.localServed[0] = 10
        game.served = 10
        game.visits[0] = 10
        let first = try XCTUnwrap(game.box)
        XCTAssertFalse(game.swap(-1, 2, in: first))
        XCTAssertFalse(game.swap(3, 6, in: first))
        XCTAssertFalse(game.ship(first, now: 1_002))
        let pair = try XCTUnwrap(first.suggestedSwap(game.arrangement(first)))
        XCTAssertTrue(game.swap(pair.0, pair.1, in: first))
        XCTAssertEqual(game.arrangement(first), first.target)
        XCTAssertTrue(SavedGame(bakery: game).valid)
        let data = try JSONEncoder().encode(game)
        game = try JSONDecoder().decode(Bakery.self, from: data)
        XCTAssertEqual(game.arrangement(first), first.target)
        let solved = game
        XCTAssertFalse(game.ship(first, now: 1_003), "No tarts or buns in stock yet")
        XCTAssertEqual(game, solved)
        for food in game.menu where game.plates[food.id].stock == 0 {
            XCTAssertTrue(game.start(food, now: 1_004))
        }
        game.settle(now: 1_009.5)
        let stocked = game
        XCTAssertTrue(game.ship(first, now: 1_010))
        for food in game.menu {
            XCTAssertEqual(game.plates[food.id].stock, stocked.plates[food.id].stock - 1)
        }
        XCTAssertNil(game.box)
        XCTAssertEqual(game.coins, 25 + first.reward)
        XCTAssertEqual(game.boxCount, 1)
        let paid = game
        XCTAssertFalse(game.swap(1, 2, in: first))
        XCTAssertFalse(game.ship(first, now: 1_011))
        XCTAssertEqual(paid, game)
        XCTAssertTrue(SavedGame(bakery: game).valid)
    }

    func testCompletingARouteAddsIncomeAndSubsequentBoxesWaitUntilTomorrow() throws {
        var game = Bakery(now: 500)
        game.unlocked = 6
        game.branches = 5
        game.served = 150
        game.localServed = Array(repeating: 30, count: 5)
        game.visits[0] = 150
        let baseRate = game.passiveRate
        for branch in District.allCases {
            if branch != game.district { XCTAssertTrue(game.travel(to: branch, now: 500)) }
            for chapter in 0..<3 {
                let job = try XCTUnwrap(game.box)
                XCTAssertEqual(job.number, chapter)
                for food in game.menu { game.plates[food.id].stock = 2 }
                for _ in 0..<5 {
                    if let (i, j) = job.suggestedSwap(game.arrangement(job)) {
                        XCTAssertTrue(game.swap(i, j, in: job))
                    }
                }
                XCTAssertTrue(game.ship(job, now: 500))
                XCTAssertTrue(SavedGame(bakery: game).valid)
            }
            XCTAssertNil(game.box)
            XCTAssertEqual(game.passiveRate, baseRate + 2 * (branch.id + 1))
        }
        XCTAssertEqual(game.boxCount, 15)
        XCTAssertEqual(game.completedRoutes, 5)
        game.dayServed = game.dayGoal
        XCTAssertNil(game.box)
        XCTAssertTrue(game.newDay(.tips))
        XCTAssertEqual(game.box?.number, 3)
        XCTAssertEqual(game.settle(now: 560), baseRate + 10)
        for n in 3..<100 {
            let next = BoxOrder(district: game.district, number: n)
            XCTAssertTrue(next.rules.allSatisfy { $0.satisfied(next.target, goal: next.target) })
            XCTAssertFalse(next.solved(next.initial))
        }
    }
}

