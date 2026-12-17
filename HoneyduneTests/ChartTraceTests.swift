import XCTest
@testable import Honeydune

final class ChartTraceTests: XCTestCase {
    func testTracingAndTappingTreatEarlierSquaresDifferently() {
        var chart = ChartTrace(.crumb, draft: [Int.max, Int.min])
        XCTAssertEqual(chart.path, [12])
        XCTAssertFalse(chart.canUndo)
        for invalid in [12, 16, Int.max, Int.min] {
            XCTAssertEqual(chart.move(to: invalid, tapping: true), .ignored)
        }
        XCTAssertEqual(chart.move(to: 10, tapping: true), .diagonal)
        XCTAssertEqual(chart.move(to: 13, tapping: false), .step)
        XCTAssertEqual(chart.move(to: 9, tapping: false), .step)
        XCTAssertEqual(chart.move(to: 10, tapping: false), .step)
        XCTAssertEqual(chart.move(to: 13, tapping: false), .crossing)
        XCTAssertEqual(chart.path, [12,13,9,10])
        XCTAssertEqual(chart.move(to: 13, tapping: true), .back(2))
        XCTAssertEqual(chart.path, [12,13])
        chart.undo()
        XCTAssertEqual(chart.path, [12,13,9,10])
        XCTAssertEqual(chart.move(to: 9, tapping: false), .back(1))
        XCTAssertEqual(chart.path, [12,13,9])
        chart.reset()
        XCTAssertEqual(chart.path, [12])
        chart.undo()
        XCTAssertEqual(chart.path, [12,13,9])
    }

    func testRestoredRoutesAndMultiCellHintsAreReversible() {
        let ordinary = [12,13,14,15,11]
        var chart = ChartTrace(.crumb, draft: ordinary)
        XCTAssertTrue(chart.done)
        XCTAssertFalse(chart.withPearl)
        XCTAssertEqual(chart.move(to: 7, tapping: true), .atFlag)
        XCTAssertEqual(chart.hint(pearl: true), .back(2))
        XCTAssertEqual(chart.path, [12,13,14,10])
        chart.undo()
        XCTAssertEqual(chart.path, ordinary)
        chart.undo()
        XCTAssertEqual(chart.path, Array(ordinary.dropLast()))
        for _ in 0..<12 where !chart.done { _ = chart.hint(pearl: true) }
        XCTAssertTrue(chart.withPearl)
        XCTAssertTrue(chart.done)
        XCTAssertEqual(chart.delivered, 1)
        XCTAssertEqual(chart.hint(pearl: true), .ignored)
    }

    func testACompletePearlRouteStaysOnItsOwnWaterAt120Hz() {
        for trip in Voyage.allCases {
            var chart = ChartTrace(trip, draft: [])
            let n = chart.puzzle.n
            for _ in 0..<(n * n) where !chart.done {
                XCTAssertEqual(chart.hint(pearl: true), .step)
            }
            XCTAssertTrue(chart.done)
            XCTAssertTrue(chart.withPearl)
            let track = Wake(path: chart.path, side: n)
            XCTAssertLessThanOrEqual(track.duration, 5.4)
            XCTAssertEqual(track.position(at: track.travel(-2)), track.point(chart.puzzle.start))
            XCTAssertEqual(track.position(at: track.travel(50)), track.point(chart.puzzle.finish))
            var previous = 0.0
            for frame in 0...Int(ceil(track.duration * 120)) {
                let d = track.travel(Double(frame) / 120)
                XCTAssertGreaterThanOrEqual(d, previous)
                XCTAssertLessThanOrEqual(d - previous, 0.07)
                let p = track.position(at: d)
                let cell = Int(p.y) * n + Int(p.x)
                XCTAssertTrue(chart.path.contains(cell))
                XCTAssertFalse(chart.puzzle.reefs.contains(cell))
                previous = d
            }
            for (step, cell) in chart.path.enumerated() {
                let p = track.position(at: Double(step)), center = track.point(cell)
                XCTAssertLessThanOrEqual(hypot(p.x - center.x, p.y - center.y), 0.1)
            }
        }
    }
}
