import XCTest
@testable import Honeydune

final class CounterLayoutTests: XCTestCase {
    func testEveryUsableSizeReservesBothRowsAndTheNavigationBar() {
        for width in stride(from: 280, through: 1_005, by: 17) {
            for height in stride(from: 249, through: 984, by: 13) {
                let layout = CounterLayout(size: CGSize(width: width, height: height))
                guard !layout.useList else { continue }

                XCTAssertGreaterThanOrEqual(layout.sky.width, 318)
                XCTAssertGreaterThanOrEqual(layout.bench.width, 318)
                XCTAssertGreaterThanOrEqual(layout.row, 78)
                XCTAssertGreaterThanOrEqual(layout.strip, 44)
                XCTAssertGreaterThanOrEqual(layout.guests, 170)
                let header: CGFloat = 59
                XCTAssertGreaterThanOrEqual(layout.sky.height - header - layout.guests, 44)
                XCTAssertEqual(layout.row * 2 + 8 + layout.strip + layout.bar, layout.bench.height)
                if layout.columns {
                    XCTAssertEqual(layout.bench.width + layout.sky.width, CGFloat(width))
                    XCTAssertEqual(layout.sky.height, CGFloat(height))
                    XCTAssertEqual(layout.bench.height, CGFloat(height))
                } else {
                    XCTAssertEqual(layout.bench.height + layout.sky.height, CGFloat(height))
                    XCTAssertEqual(layout.sky.width, CGFloat(width))
                    XCTAssertEqual(layout.bench.width, CGFloat(width))
                }
            }
        }
    }

    func testResizeTransitionsDoNotRequireADeviceClass() {
        for offered in [CGSize(width: 302, height: 820), CGSize(width: 710, height: 280),
                        CGSize(width: 369, height: 470)] {
            XCTAssertTrue(CounterLayout(size: offered).useList)
        }
        for offered in [CGSize(width: 320, height: 560), CGSize(width: 375, height: 667),
                        CGSize(width: 402, height: 778), CGSize(width: 440, height: 860),
                        CGSize(width: 466, height: 590), CGSize(width: 669, height: 860)] {
            let layout = CounterLayout(size: offered)
            XCTAssertFalse(layout.useList)
            XCTAssertFalse(layout.columns)
        }
        for offered in [CGSize(width: 644, height: 308), CGSize(width: 874, height: 360),
                        CGSize(width: 905, height: 605)] {
            let layout = CounterLayout(size: offered)
            XCTAssertFalse(layout.useList)
            XCTAssertTrue(layout.columns)
        }
    }

    func testCounterDoesNotShrinkAtCompactThreshold() {
        for width in [320, 375, 402, 440, 466, 669] {
            var previous = CounterLayout(size: CGSize(width: width, height: 600))
            for h in 601...950 {
                let next = CounterLayout(size: CGSize(width: width, height: h))
                XCTAssertGreaterThanOrEqual(next.bench.height, previous.bench.height)
                XCTAssertGreaterThanOrEqual(next.sky.height, previous.sky.height)
                XCTAssertFalse(!previous.compact && next.compact)
                previous = next
            }
        }
    }

    @MainActor func testResizingDuringALiftRequiresANewGesture() {
        let delivery = HandDelivery()
        let epoch = delivery.generation
        let point = CGPoint(x:80, y:55)
        XCTAssertTrue(delivery.carry(.croissant, at: point, beganIn: epoch))
        XCTAssertEqual(delivery.carriedFood, .croissant)
        delivery.cancelDrag()
        XCTAssertNil(delivery.hold)
        XCTAssertNil(delivery.carriedFood)
        XCTAssertFalse(delivery.carry(.croissant, at: point, beganIn: epoch))
        XCTAssertNil(delivery.hold)
        XCTAssertTrue(delivery.carry(.milk, at: point, beganIn: delivery.generation))
        XCTAssertEqual(delivery.carriedFood, .milk)
    }
}
