import Foundation
import XCTest
@testable import Honeydune

final class SoloReplayTests: XCTestCase {
    private func reopen(_ run: Shift, _ tape: SoloRecording) throws -> (Shift, SoloRecording) {
        let stored = try XCTUnwrap(tape.save(run))
        let bytes = try JSONEncoder().encode(stored)
        let decoded = try JSONDecoder().decode(SoloSave.self, from: bytes)
        let (resumed, recording) = try XCTUnwrap(decoded.restore())
        var expected = run
        SoloAction.release.perform(on: &expected)
        XCTAssertEqual(resumed.fingerprint, expected.fingerprint)
        XCTAssertEqual(resumed.chefs.map(\.stick), [.zero, .zero])
        XCTAssertEqual(resumed.elapsed, run.elapsed)
        XCTAssertEqual(resumed.remaining, run.remaining)
        XCTAssertEqual(resumed.chosen, run.chosen)
        XCTAssertEqual(resumed.queue, run.queue)
        XCTAssertEqual(resumed.selectedTicket, run.selectedTicket)
        XCTAssertEqual(resumed.points, run.points)
        XCTAssertEqual(resumed.style, run.style)
        XCTAssertTrue(resumed.events.isEmpty)
        return (resumed, recording)
    }

    func testFirstBatchRestoresBeforeTheClockAndPlaysExactlyOnce() throws {
        var run = Shift(kitchen: ServiceBook.kitchen(1), tutorial: true)
        var tape = SoloRecording(run)
        for cell in [21, 27, 3] {tape.perform(.work(.station(cell)), on: &run)}
        for _ in 0..<70 {run.step()}
        XCTAssertTrue(run.intro)
        XCTAssertEqual(run.elapsed, 0)
        XCTAssertFalse(run.chefs[0].line.isEmpty)
        (run, tape) = try reopen(run, tape)
        for _ in 0..<480 {run.step()}
        XCTAssertFalse(run.intro)
        XCTAssertEqual(run.completed, 1)
        XCTAssertGreaterThan(run.points, 0)
        (run, tape) = try reopen(run, tape)
        let prior = run.points
        for _ in 0..<100 {run.step()}
        XCTAssertEqual(run.points, prior)
    }

    func testTapsAndManualControlsHaveTheSameOutcomeAcrossMultipleReloads() throws {
        for id in [1, 2, 9, 10, 18, 21, 26, 30] {
            var run = Shift(kitchen: ServiceBook.kitchen(id))
            var tape = SoloRecording(run)
            for t in 0..<1290 {
                switch t % 310 {
                case 0: tape.perform(.choose(1-run.chosen), on: &run)
                case 3...48:
                    let direction = TilePoint(sin(Float(t) / 14.5), cos(Float(t) / 23.0))
                    tape.perform(.work(.stick(direction)), on: &run)
                case 49: tape.perform(.work(.stick(.zero)), on: &run)
                case 50: tape.perform(.work(.dash), on: &run)
                case 72: tape.perform(.work(.use), on: &run)
                case 83: tape.perform(.work(.pass), on: &run)
                case 98:
                    if let order = run.queue.last {tape.perform(.select(order.id), on: &run)}
                case 115: tape.perform(.work(.floor(23)), on: &run)
                case 150:
                    if let target = run.stationCells.last {tape.perform(.work(.station(target)), on: &run)}
                case 290: tape.perform(.work(.cancel), on: &run)
                default: break
                }
                run.step()
                if [38, 503, 1240].contains(t) {(run, tape) = try reopen(run, tape)}
            }
        }
    }

    func testDailySeedAndChangingMenuSurviveAReplay() throws {
        var run = Shift(kitchen: ServiceBook.kitchen(30), style: .daily, seed: 20451)
        var tape = SoloRecording(run)
        for frame in 0..<2682 {
            if frame % 65 == 0 {
                switch run.hint(for: run.chosen).task {
                case .use(let id): tape.perform(.work(.station(id)), on: &run)
                case .change(let id): tape.perform(.choose(id), on: &run)
                default: break
                }
            }
            run.step()
        }
        let (resumed, _) = try reopen(run, tape)
        XCTAssertGreaterThan(resumed.completed, 0)
        XCTAssertEqual(resumed.randomness, run.randomness)
        XCTAssertEqual(resumed.seed, 20451)
        XCTAssertEqual(resumed.orderDeck, run.orderDeck)
    }

    func testEveryKitchenRestoresARealOrderAtMidShift() throws {
        for id in 1...30 {
            var run = Shift(kitchen: ServiceBook.kitchen(id))
            var tape = SoloRecording(run)
            for frame in 0..<(run.kitchen.seconds * 30) {
                if frame % 42 == 0 {
                    switch run.hint(for: run.chosen).task {
                    case .use(let id): tape.perform(.work(.station(id)), on: &run)
                    case .change(let id): tape.perform(.choose(id), on: &run)
                    default: break
                    }
                }
                run.step()
            }
            let (restored, _) = try reopen(run, tape)
            XCTAssertGreaterThan(restored.completed, 0, "Kitchen \(id)")
            XCTAssertEqual(restored.orderDeck, run.orderDeck)
        }
    }

    func testCorruptedInputsAreDiscardedInIsolation() throws {
        var run = Shift(kitchen: ServiceBook.kitchen(1))
        var tape = SoloRecording(run)
        tape.perform(.work(.station(21)), on: &run)
        run.advance(1)
        let snapshot = try XCTUnwrap(tape.save(run))
        let encoder = JSONEncoder()
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(snapshot)) as? [String:Any])
        func damaged(_ change: [String:Any]) throws {
            let bytes = try JSONSerialization.data(withJSONObject: original.merging(change) {_, new in new})
            let decoded = try JSONDecoder().decode(SoloSave.self, from: bytes)
            XCTAssertNil(decoded.restore())
        }
        try damaged(["ticks": -5])
        try damaged(["ticks": 43_201])
        try damaged(["format": 90])
        try damaged(["level": 31])
        try damaged(["hand": 2])
        try damaged(["digest": run.fingerprint ^ 1])
        try damaged(["commands": ""])
        try damaged(["commands": 0])
        try damaged(["commands": Data(repeating: 4, count: 280_001).base64EncodedString()])
        for bytes: [UInt8] in [[0], [0,0,2,3], [0,0,250], [0,0,1,63,0],
                               [0,0,7,0,0,128,127,0,0,0,0], [2,0,10,1,0,10]] {
            let check = bytes.reduce(UInt32(2166136261)) { ($0 ^ UInt32($1)) &* 16777619 }
            try damaged(["commands": Data(bytes).base64EncodedString(), "checksum": check])
        }
    }

    func testPracticeTeamAndFinishedRoundsNeverCreateSoloSaves() {
        let practice = Shift(kitchen: ServiceBook.kitchen(1), style: .practice)
        let team = Shift(kitchen: ServiceBook.kitchen(2), team: true)
        var done = Shift(kitchen: ServiceBook.kitchen(1))
        while !done.ended {done.step()}
        for run in [practice, team, done] {XCTAssertNil(SoloRecording(run).save(run))}
    }
}
