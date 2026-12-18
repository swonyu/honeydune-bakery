import XCTest
import simd
@testable import Honeydune

final class KitchenReplayTests: XCTestCase {
    func testNearWaypointStationTapEventuallyPicksUpDough() {
        var shift = Shift(kitchen: ServiceBook.kitchen(1), style: .practice)
        XCTAssertTrue(complete(.floor(29), as: 0, in: &shift))
        XCTAssertTrue(shift.send(.stick(TilePoint(0, -0.9706283)), as: 0))
        step(16, in: &shift)
        let distance = simd_distance(shift.chefs[0].spot, FloorPlan.center(22))
        XCTAssertGreaterThan(distance, 0.00071)
        XCTAssertLessThan(distance, 0.001)

        XCTAssertTrue(complete(.station(21), as: 0, in: &shift, limit: 600))
        XCTAssertEqual(shift.chefs[0].hand?.food, .raw(.dough))
        XCTAssertFalse(shift.chefs[0].occupied)
    }

    func testPassPreservesReceiversPendingStationAndQueuedBell() {
        var shift = Shift(kitchen: ServiceBook.kitchen(1), style: .practice)
        XCTAssertTrue(stagePass(in: &shift))
        XCTAssertTrue(shift.send(.station(27), as: 1))
        XCTAssertTrue(shift.send(.station(3), as: 1))
        XCTAssertTrue(shift.send(.pass, as: 0))
        XCTAssertFalse(shift.send(.pass, as: 0))
        shift.step()

        XCTAssertEqual(shift.chefs[1].task, .use(27))
        XCTAssertEqual(shift.chefs[1].line, [3])
        XCTAssertNil(shift.chefs[1].hand)
        XCTAssertTrue(until(&shift, limit: 720) { $0.completed == 1 })
        XCTAssertEqual(shift.handoffs, 1)
        XCTAssertEqual(shift.links, 1)
        XCTAssertEqual(shift.lastDelivery?.food, .croissant)
        XCTAssertTrue(shift.lastDelivery?.linked == true)
        XCTAssertEqual(itemCount(in: shift), 0)
    }

    func testPassEndpointFollowsReceiverWhileDashing() throws {
        var shift = Shift(kitchen: ServiceBook.kitchen(1), style: .practice)
        XCTAssertTrue(stagePass(in: &shift))
        let launchPosition = shift.chefs[1].spot
        XCTAssertTrue(shift.send(.pass, as: 0))
        XCTAssertTrue(shift.send(.stick(TilePoint(0, 1)), as: 1))
        XCTAssertTrue(shift.send(.dash, as: 1))
        XCTAssertTrue(until(&shift, limit: 90) { $0.parcel?.left == 1 })
        let finalFlight = try XCTUnwrap(shift.parcel)

        XCTAssertGreaterThan(simd_distance(launchPosition, finalFlight.end), 1)
        XCTAssertLessThan(simd_distance(finalFlight.end, shift.chefs[1].spot), 0.001)
        shift.step()
        XCTAssertLessThan(simd_distance(finalFlight.end, shift.chefs[1].spot), 0.15)
        XCTAssertEqual(shift.chefs[1].hand?.food, .raw(.dough))
        XCTAssertTrue(shift.chefs[1].hand?.linked == true)
        XCTAssertNil(shift.parcel)
        XCTAssertEqual(itemCount(in: shift), 1)
    }

    func testFirstTutorialBakeReleasesClockBeforeStockpiling() throws {
        var shift = Shift(kitchen: ServiceBook.kitchen(1), tutorial: true)
        let initialPatience = try XCTUnwrap(shift.activeOrder).patience
        XCTAssertTrue(complete(.station(21), as: 0, in: &shift))
        XCTAssertEqual(shift.elapsed, 0)
        XCTAssertTrue(complete(.station(27), as: 0, in: &shift))
        XCTAssertEqual(shift.chefs[0].hand?.food, .plate(.croissant))
        XCTAssertEqual(shift.elapsed, 0)
        XCTAssertTrue(shift.runningClock)

        for cell in [2, 4, 14] {
            XCTAssertTrue(complete(.station(cell), as: 0, in: &shift))
            XCTAssertEqual(shift.tables[cell]?.item?.food, .plate(.croissant))
            if cell != 14 {
                XCTAssertTrue(complete(.station(21), as: 0, in: &shift))
                XCTAssertTrue(complete(.station(27), as: 0, in: &shift))
            }
        }
        XCTAssertGreaterThan(shift.elapsed, 360)
        XCTAssertLessThan(try XCTUnwrap(shift.activeOrder).patience, initialPatience)
        XCTAssertEqual(shift.completed, 0)
        XCTAssertEqual(shift.earnings, 0)
    }

    func testChefsDoNotShareACenterWhenPushingAgainstWall() {
        var shift = Shift(kitchen: ServiceBook.kitchen(1), style: .practice)
        for chef in 0...1 { XCTAssertTrue(shift.send(.stick(TilePoint(1, 0)), as: chef)) }
        for _ in 0..<180 {
            shift.step()
            XCTAssertTrue(shift.chefs.allSatisfy { shift.kitchen.floor.legal($0.spot) })
            XCTAssertGreaterThan(chefSeparation(in: shift), 0.001, "Tick \(shift.ticks)")
        }
    }

    func testChefsShareAWorkTileAndFinishBothMachinesWithoutOverlapping() {
        var shift = Shift(kitchen: ServiceBook.kitchen(3), style: .practice)
        XCTAssertTrue(complete(.station(7), as: 0, in: &shift))
        XCTAssertTrue(complete(.station(13), as: 1, in: &shift))
        XCTAssertTrue(complete(.floor(17), as: 0, in: &shift))
        XCTAssertTrue(complete(.floor(31), as: 1, in: &shift))
        XCTAssertTrue(shift.send(.floor(24), as: 0))
        XCTAssertTrue(shift.send(.floor(24), as: 1))
        XCTAssertTrue(until(&shift) { $0.chefs.allSatisfy { FloorPlan.cell($0.spot) == 24 } })
        XCTAssertTrue(shift.send(.station(23), as: 0))
        XCTAssertTrue(shift.send(.station(25), as: 1))

        var sharedWorkTicks = 0
        var minimumSeparation = Float.greatestFiniteMagnitude
        for _ in 0..<235 {
            shift.step()
            if shift.chefs[0].tending == 23 && shift.chefs[1].tending == 25 {
                sharedWorkTicks += 1
                minimumSeparation = min(minimumSeparation, chefSeparation(in: shift))
            }
        }
        XCTAssertGreaterThan(sharedWorkTicks, 60)
        XCTAssertGreaterThan(minimumSeparation, 0.001)
        XCTAssertEqual(shift.chefs[0].hand?.food, .plate(.karak))
        XCTAssertEqual(shift.chefs[1].hand?.food, .plate(.croissant))
        XCTAssertEqual(itemCount(in: shift), 2)
    }

    func testEveryKitchenMenuCanBePreparedAndDeliveredInPractice() throws {
        XCTAssertEqual(ServiceBook.all.map(\.id), Array(1...30))
        var totalReached = 0
        var skyTrips = 0
        for kitchen in ServiceBook.all {
            XCTAssertTrue(kitchen.issues.isEmpty, "Kitchen \(kitchen.id) \(kitchen.issues)")
            var shift = Shift(kitchen: kitchen, style: .practice, seed: 12)
            var reached = Set<Treat>()
            for _ in kitchen.menu {
                let dish = try XCTUnwrap(shift.queue.first?.dish, "Kitchen \(kitchen.id)")
                if let failure = deliver(dish, in: &shift) {
                    XCTFail("Kitchen \(kitchen.id), dish \(dish), tick \(shift.ticks): \(failure)")
                    return
                }
                reached.insert(dish)
            }
            XCTAssertEqual(reached, Set(kitchen.menu), "Kitchen \(kitchen.id)")
            XCTAssertEqual(shift.completed, kitchen.menu.count)
            XCTAssertEqual(itemCount(in: shift), 0)
            if kitchen.bridge { XCTAssertGreaterThan(shift.handoffs, 0, "Kitchen \(kitchen.id)") }
            XCTAssertEqual(shift.medal, 0)
            XCTAssertEqual(shift.earnings, 0)
            XCTAssertEqual(shift.misses, 0)
            skyTrips += shift.handoffs
            totalReached += reached.count
        }
        XCTAssertEqual(totalReached, 117)
        XCTAssertGreaterThan(skyTrips, 0)
    }

    func testSkyTrayCrossesCanalAndPreservesAPlatterUntilItIsClaimed() {
        var shift = Shift(kitchen: ServiceBook.kitchen(10), style: .practice)
        XCTAssertTrue(complete(.station(1), as: 0, in: &shift))
        XCTAssertFalse(shift.send(.station(20), as: 0))
        XCTAssertTrue(complete(.station(30), as: 0, in: &shift))
        XCTAssertTrue(shift.flightInProgress)
        XCTAssertEqual(shift.parcel?.dock, 32)
        XCTAssertEqual(shift.parcel?.tray.food, .raw(.dough))
        XCTAssertNil(shift.chefs[0].hand)
        XCTAssertEqual(itemCount(in: shift), 1)
        XCTAssertTrue(until(&shift, limit: 75) { $0.parcel == nil })
        XCTAssertEqual(shift.tables[32]?.item?.food, .raw(.dough))
        XCTAssertTrue(complete(.station(32), as: 1, in: &shift))
        XCTAssertNil(shift.tables[32]?.item)
        XCTAssertTrue(shift.chefs[1].hand?.linked == true)
        XCTAssertTrue(complete(.station(20), as: 1, in: &shift))
        XCTAssertEqual(shift.chefs[1].hand?.food, .plate(.croissant))
        XCTAssertTrue(complete(.station(5), as: 1, in: &shift))
        XCTAssertEqual(shift.completed, 1)
        XCTAssertEqual(shift.links, 1)
        XCTAssertEqual(itemCount(in: shift), 0)
    }

    func testTouchCommandsCanEarnAStarInEveryTimedKitchen() throws {
        for kitchen in ServiceBook.all {
            var shift = Shift(kitchen: kitchen, style: .rush, seed: 0)
            while !shift.ended && shift.completed < kitchen.goal {
                let dish = try XCTUnwrap(shift.queue.first?.dish, "Kitchen \(kitchen.id)")
                if let failure = deliver(dish, in: &shift) {
                    XCTFail("Kitchen \(kitchen.id), dish \(dish), tick \(shift.ticks): \(failure)")
                    return
                }
            }
            XCTAssertGreaterThanOrEqual(shift.medal, 1, "Kitchen \(kitchen.id)")
            XCTAssertGreaterThan(shift.earnings, 0, "Kitchen \(kitchen.id)")
        }
    }

    func testFloorCommandStopsStationRouteAndQueuedWork() {
        var shift = Shift(kitchen: ServiceBook.kitchen(1), style: .practice)
        XCTAssertTrue(shift.send(.station(21), as: 0))
        XCTAssertTrue(shift.send(.station(27), as: 0))
        XCTAssertTrue(shift.send(.station(3), as: 0))
        XCTAssertEqual(shift.chefs[0].line, [27, 3])
        XCTAssertTrue(complete(.floor(29), as: 0, in: &shift))
        step(120, in: &shift)
        XCTAssertEqual(shift.chefs[0].spot, FloorPlan.center(29))
        XCTAssertNil(shift.chefs[0].task)
        XCTAssertTrue(shift.chefs[0].line.isEmpty)
        XCTAssertEqual(itemCount(in: shift), 0)
    }

    func testBoardPausesWhenChefLeavesAndPartnerCanFinishIt() throws {
        var shift = Shift(kitchen: ServiceBook.kitchen(4))
        let berries = try XCTUnwrap(nearest(.crate(.berry), chef: 0, in: shift))
        let board = try XCTUnwrap(nearest(.tool(.board), chef: 0, in: shift))
        XCTAssertTrue(complete(.station(berries), as: 0, in: &shift))
        XCTAssertTrue(shift.send(.station(board), as: 0))
        XCTAssertTrue(until(&shift) { $0.chefs[0].tending == board })
        let left = try XCTUnwrap(shift.tables[board]).remaining
        XCTAssertGreaterThan(left, 0)
        XCTAssertTrue(shift.send(.cancel, as: 0))
        step(135, in: &shift)
        XCTAssertEqual(shift.tables[board]?.remaining, left)
        XCTAssertTrue(complete(.station(board), as: 1, in: &shift))
        XCTAssertEqual(shift.chefs[1].hand?.food, .filling(.tart))
        XCTAssertTrue(shift.chefs[1].hand?.linked == true)
        XCTAssertEqual(itemCount(in: shift), 1)
    }

    func testOvenScorchesAtTwelveSecondsAndBatchCanBeComposted() {
        var shift = Shift(kitchen: ServiceBook.kitchen(1))
        XCTAssertTrue(complete(.station(21), as: 0, in: &shift))
        XCTAssertTrue(shift.send(.station(27), as: 0))
        XCTAssertTrue(until(&shift) { $0.chefs[0].tending == 27 })
        XCTAssertTrue(shift.send(.cancel, as: 0))
        XCTAssertTrue(until(&shift) { $0.tables[27]?.ready == true })
        step(12 * 60 - 1, in: &shift)
        XCTAssertEqual(shift.tables[27]?.item?.food, .plate(.croissant))
        XCTAssertEqual(shift.spoiled, 0)
        shift.step()
        XCTAssertEqual(shift.tables[27]?.item?.food, .burnt)
        XCTAssertEqual(shift.spoiled, 1)
        XCTAssertEqual(shift.takeEvents().filter { $0 == .scorch(27) }.count, 1)
        XCTAssertTrue(complete(.station(27), as: 0, in: &shift))
        XCTAssertEqual(shift.chefs[0].hand?.food, .burnt)
        XCTAssertTrue(complete(.station(52), as: 0, in: &shift))
        XCTAssertEqual(itemCount(in: shift), 0)
    }

    func testTicketExpiresOnDeadlineAndSelectionDoesNotLeakToNextOrder() throws {
        var shift = Shift(kitchen: ServiceBook.kitchen(1))
        let original = try XCTUnwrap(shift.queue.first)
        shift.select(original.id)
        step(original.total - 1, in: &shift)
        XCTAssertEqual(shift.activeOrder?.id, original.id)
        XCTAssertEqual(shift.activeOrder?.patience, 1)
        XCTAssertEqual(shift.misses, 0)
        shift.step()
        XCTAssertEqual(shift.misses, 1)
        XCTAssertNil(shift.selectedTicket)
        XCTAssertNotEqual(shift.activeOrder?.id, original.id)
        XCTAssertEqual(shift.takeEvents().filter { $0 == .missed(original.dish) }.count, 1)
    }

    func testFractionalFramesEndAtExactTickAndRejectFurtherCommands() {
        var shift = Shift(kitchen: ServiceBook.kitchen(1))
        for _ in 0..<1_200 { shift.advance(1.0 / 180.0) }
        XCTAssertEqual(shift.ticks, 400)
        for bad: Double in [.nan, .infinity, -1, 0] { shift.advance(bad) }
        XCTAssertEqual(shift.ticks, 400)
        shift.advance(100)
        XCTAssertEqual(shift.ticks, 460)
        XCTAssertTrue(until(&shift, limit: 4_200) { $0.ended })
        XCTAssertEqual(shift.ticks, 4_200)
        XCTAssertEqual(shift.elapsed, 4_200)
        XCTAssertEqual(shift.seconds, 0)
        XCTAssertEqual(shift.takeEvents().filter { $0 == .end }.count, 1)
        XCTAssertFalse(shift.send(.dash))
        XCTAssertFalse(shift.send(.station(21), as: 0))
        shift.step()
        shift.advance(1)
        XCTAssertEqual(shift.ticks, 4_200)
        XCTAssertTrue(shift.takeEvents().isEmpty)
    }

    private func stagePass(in shift: inout Shift) -> Bool {
        complete(.station(21), as: 0, in: &shift) &&
            complete(.floor(23), as: 0, in: &shift) &&
            complete(.floor(26), as: 1, in: &shift)
    }

    private func chefSeparation(in shift: Shift) -> Float {
        simd_distance(shift.chefs[0].spot, shift.chefs[1].spot)
    }

    private func itemCount(in shift: Shift) -> Int {
        shift.chefs.compactMap(\.hand).count + shift.tables.compactMap { $0?.item }.count +
            (shift.parcel == nil ? 0 : 1)
    }

    private func step(_ ticks: Int, in shift: inout Shift) {
        for _ in 0..<ticks { shift.step() }
    }

    private func until(_ shift: inout Shift, limit: Int = 1_200, _ done: (Shift) -> Bool) -> Bool {
        for _ in 0..<limit {
            if done(shift) || shift.ended { break }
            shift.step()
        }
        return done(shift)
    }

    private func complete(_ command: Command, as chef: Int, in shift: inout Shift, limit: Int = 1_200) -> Bool {
        shift.send(command, as: chef) && until(&shift, limit: limit) { !$0.chefs[chef].occupied }
    }

    private func nearest(_ kind: Worktop, chef: Int, in shift: Shift) -> Int? {
        let start = shift.chefs[chef].spot
        var best: (cell: Int, distance: Float)?
        for cell in shift.stationCells where shift.tables[cell]?.kind == kind {
            guard let route = shift.kitchen.floor.route(from: start, to: shift.kitchen.sides(of: cell),
                                                        avoiding: shift.chefs[1 - chef].spot) else { continue }
            var previous = start
            var distance: Float = 0
            for waypoint in route {
                distance += simd_distance(previous, waypoint)
                previous = waypoint
            }
            if distance < (best?.distance ?? .infinity) { best = (cell, distance) }
        }
        return best?.cell
    }

    private func deliver(_ dish: Treat, in shift: inout Shift) -> String? {
        guard let first = dish.steps.first else { return "Recipe has no steps" }
        var chef = nearest(first, chef: 0, in: shift) == nil ? 1 : 0
        let before = shift.completed
        for (index, kind) in dish.steps.enumerated() {
            if nearest(kind, chef: chef, in: shift) == nil {
                let partner = 1 - chef
                guard let port = nearest(.skyTray, chef: chef, in: shift),
                      let landing = nearest(.skyTray, chef: partner, in: shift),
                      complete(.station(port), as: chef, in: &shift), shift.parcel?.dock == landing,
                      complete(.station(landing), as: partner, in: &shift),
                      shift.chefs[partner].hand?.linked == true else { return "Sky tray transfer failed" }
                chef = partner
            }
            guard let station = nearest(kind, chef: chef, in: shift),
                  complete(.station(station), as: chef, in: &shift) else { return "Cannot reach \(kind)" }
            if kind != .bell && shift.chefs[chef].hand?.food.stage(for: dish) != index + 1 {
                return "Wrong output from \(kind)"
            }
        }
        return shift.completed == before + 1 && itemCount(in: shift) == 0 ? nil : "Delivery or item total"
    }
}
