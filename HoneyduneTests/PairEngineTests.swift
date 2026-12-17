import Foundation
import XCTest
@testable import Honeydune

/// Both peers use production encoders, clocks, simulation and event queues.
/// Only packet delivery time and the initial nonces are controlled here.
private struct LocalMatch {
    var host: PairEngine
    var guest: PairEngine
    var dropped = 0
    var heartbeats = 0
    var now = 0
    var lastDue = [-1, -1]
    var wire: [[(Int, Data)]] = [[], []]
    var count = [0, 0]
    let delay: Int

    init(_ level: Int = 2, delay: Int = 0) {
        self.delay = delay
        host = PairEngine(latest: level, nonce: 1)
        guest = PairEngine(latest: 30, nonce: 0x1234)
        advance(36)
    }

    mutating func queue(_ packets: [KitchenPacket], to player: Int) {
        for packet in packets {
            count[player] += 1
            let n = count[player]
            if !packet.reliable {
                heartbeats += 1
                if delay > 0 && n % 4 == 0 {
                    dropped += 1
                    continue
                }
            }
            let variation = delay > 0 ? ((n * 7) % 5) - 2 : 0
            let retry = delay > 0 && packet.reliable && n % 19 == 0 ? 7 : 0
            var due = max(now, now + delay + variation + retry)
            if packet.reliable {
                due = max(lastDue[player], due)
                lastDue[player] = due
            }
            wire[player].append((due, packet.data))
        }
    }

    mutating func frame() {
        now += 1
        queue(host.takePackets(), to: 1)
        queue(guest.takePackets(), to: 0)
        for p in 0...1 {
            let batch = wire[p].filter { $0.0 <= now }
            wire[p].removeAll { $0.0 <= now }
            for (_, data) in batch {
                if p == 0 {host.receive(data)}
                else {guest.receive(data)}
            }
        }
        host.advance(1.0 / 60)
        guest.advance(1.0 / 60)
    }

    mutating func advance(_ frames: Int) {
        for _ in 0..<frames {frame()}
    }

    mutating func begin(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(host.phase, .briefing, file: file, line: line)
        XCTAssertEqual(guest.phase, .briefing, file: file, line: line)
        guest.ready()
        host.ready()
        advance(235)
        XCTAssertEqual(host.phase, .cooking, file: file, line: line)
        XCTAssertEqual(guest.phase, .cooking, file: file, line: line)
    }

    mutating func play() {
        for i in 0..<(host.live.kitchen.seconds * 60 + 260) {
            if i % 30 == 0 {
                if case .use(let id) = host.live.hint(for: 0).task {host.command(.station(id))}
                if case .use(let id) = guest.live.hint(for: 1).task {guest.command(.station(id))}
            }
            frame()
            if host.phase == .complete && guest.phase == .complete {break}
        }
    }
}

final class PairEngineTests: XCTestCase {
    func testBothPhonesAgreeOnSeatsAndEarliestSharedProgress() {
        for n in [1, 2, 3, 16, 28, 30] {
            let m = LocalMatch(n)
            XCTAssertEqual(m.host.seat, 0)
            XCTAssertEqual(m.guest.seat, 1)
            XCTAssertEqual(m.host.live.kitchen.id, max(n, 2))
            XCTAssertEqual(m.host.live.seed, m.guest.live.seed)
            XCTAssertEqual(m.host.live.queue, m.guest.live.queue)
            XCTAssertEqual(m.host.stableDigest, m.guest.stableDigest)
            XCTAssertEqual(m.host.live.queue.count, 2)
            XCTAssertNotEqual(m.host.live.activeOrder?.id, m.guest.live.activeOrder?.id)
        }
    }

    func testOneReadyPlayerCannotStartOrSpendTheClock() {
        var m = LocalMatch()
        m.guest.ready()
        m.guest.ready()
        m.advance(600)
        XCTAssertTrue(m.host.peerReady)
        XCTAssertEqual(m.host.phase, .briefing)
        XCTAssertEqual(m.guest.phase, .briefing)
        XCTAssertEqual(m.host.live.ticks, 0)
        m.host.ready()
        m.advance(40)
        XCTAssertEqual(m.host.phase, .countdown)
        XCTAssertEqual(m.guest.phase, .countdown)
        XCTAssertEqual(m.host.live.ticks, 0)
    }

    func testGuestWaitsForActualHostStartWhenClockRunsAhead() {
        var m = LocalMatch()
        m.host.ready()
        m.guest.ready()
        m.advance(155)
        for _ in 0..<50 {m.guest.advance(1.0 / 60)}
        XCTAssertEqual(m.guest.phase, .countdown)
        m.guest.command(.dash)
        XCTAssertEqual(m.guest.live.selected.cooldown, 0)
        m.advance(34)
        XCTAssertEqual(m.guest.phase, .cooking)
        m.guest.command(.dash)
        m.advance(3)
        XCTAssertGreaterThan(m.host.live.chefs[1].cooldown, 0)
        XCTAssertFalse(m.host.departed)
    }

    func testCountdownPauseDoesNotSpendTheJoinTimeout() {
        for side in 0...1 {
            var m = LocalMatch()
            m.host.ready()
            m.guest.ready()
            m.advance(47)
            if side == 0 {m.host.hold(true)} else {m.guest.hold(true)}
            m.advance(1200)
            XCTAssertTrue(m.host.paused && m.guest.paused)
            XCTAssertEqual(m.host.live.ticks, 0)
            if side == 0 {m.host.hold(false)} else {m.guest.hold(false)}
            m.advance(223)
            XCTAssertEqual(m.host.phase, .cooking)
            XCTAssertEqual(m.guest.phase, .cooking)
        }
    }

    func testEitherPauseReleasesBothMovingControlsEvenWithLatency() {
        for side in 0...1 {
            var m = LocalMatch(12, delay: 5)
            m.begin()
            m.host.command(.stick(TilePoint(0.45, 0.98)))
            m.guest.command(.stick(TilePoint(-1, 0)))
            m.advance(15)
            if side == 0 {m.host.hold(true)} else {m.guest.hold(true)}
            m.advance(60)
            let tick = m.host.live.ticks
            m.advance(45)
            XCTAssertEqual(m.host.live.ticks, tick)
            if side == 0 {m.host.hold(false)} else {m.guest.hold(false)}
            m.advance(100)
            XCTAssertTrue(m.host.live.chefs.allSatisfy { $0.stick == .zero })
            XCTAssertTrue(m.guest.live.chefs.allSatisfy { $0.stick == .zero })
            XCTAssertGreaterThan(m.host.live.ticks, tick)
            XCTAssertEqual(m.guest.phase, .cooking)
        }
    }

    func testReleasingStickStillWorksWhenTapBudgetRunsOut() {
        var m = LocalMatch()
        m.begin()
        m.host.command(.stick(TilePoint(1, 0)))
        for _ in 0..<55 {m.host.command(.use)}
        m.host.command(.stick(.zero))
        m.advance(38)
        XCTAssertEqual(m.host.live.chefs[0].stick, .zero)
        XCTAssertEqual(m.guest.live.chefs[0].stick, .zero)
        XCTAssertEqual(m.host.phase, .cooking)
    }

    func testSignalsAreTemporaryAndHaveACooldown() {
        var m = LocalMatch()
        m.begin()
        m.host.signal(1)
        m.host.signal(4)
        m.advance(22)
        XCTAssertEqual(m.guest.remoteSignal, 1)
        XCTAssertFalse(m.host.signalAvailable)
        m.advance(164)
        XCTAssertNil(m.guest.remoteSignal)
        XCTAssertTrue(m.host.signalAvailable)
        m.guest.signal(-1)
        m.guest.signal(5)
        m.advance(36)
        XCTAssertNil(m.host.remoteSignal)
    }

    func testJitterRetransmissionScoringRematchAndResultsDisconnect() {
        var m = LocalMatch(2, delay: 5)
        for level in 2...3 {
            m.begin()
            XCTAssertEqual(m.host.live.kitchen.id, level)
            m.play()
            XCTAssertEqual(m.host.phase, .complete)
            XCTAssertEqual(m.guest.phase, .complete)
            XCTAssertEqual(m.host.stableDigest, m.guest.stableDigest)
            XCTAssertGreaterThan(m.host.live.completed, 4)
            XCTAssertEqual(m.host.live.earnings, m.guest.live.earnings)
            if level == 2 {
                m.guest.repeatMatch()
                m.advance(40)
                XCTAssertTrue(m.host.peerAgain)
                XCTAssertTrue(m.host.canRepeat)
                m.host.repeatMatch()
                m.advance(60)
                XCTAssertEqual(m.host.round, 2)
                XCTAssertEqual(m.guest.live.points, 0)
            }
        }
        XCTAssertGreaterThan(m.dropped, 0)
        m.guest.exit()
        m.advance(60)
        XCTAssertEqual(m.host.phase, .complete)
        XCTAssertFalse(m.host.canRepeat)
        XCTAssertTrue(m.host.departed)
    }

    func testTimeoutAndDisconnectNeverConfirmUnfinishedFood() {
        var m = LocalMatch()
        m.begin()
        m.guest.connectionClosed()
        m.advance(920)
        XCTAssertEqual(m.guest.phase, .stopped(.left))
        XCTAssertEqual(m.host.phase, .stopped(.expired))
        XCTAssertFalse(m.guest.canRepeat || m.host.canRepeat)
    }

    func testPhoneSuspensionChargesRealSecondsToTheBreakButFreezesOrders() {
        var m = LocalMatch()
        m.begin()
        m.guest.hold(true)
        m.advance(2)
        let before = m.guest.live.ticks
        m.guest.advance(18)
        XCTAssertEqual(m.guest.live.ticks, before)
        XCTAssertEqual(m.guest.timeout, 12)
        XCTAssertFalse(m.guest.departed)
        m.guest.advance(13)
        XCTAssertEqual(m.guest.phase, .stopped(.interrupted))
        XCTAssertEqual(m.guest.live.ticks, before)
    }

    func testOnlyThePlayerWhoMadeTheMistakeSeesAPersonalHint() {
        var m = LocalMatch()
        m.begin()
        m.guest.command(.pass)
        m.advance(16)
        XCTAssertEqual(m.guest.live.help, "Pick up food before you pass.")
        XCTAssertNil(m.host.live.help)
        m.host.command(.dash)
        m.advance(20)
        XCTAssertNotNil(m.guest.live.help)
        XCTAssertEqual(m.host.phase, .cooking)
    }

    func testPauseBudgetEndsAnAbandonedRound() {
        var m = LocalMatch()
        m.begin()
        m.host.hold(true)
        m.advance(1810)
        XCTAssertEqual(m.host.phase, .stopped(.interrupted))
        XCTAssertEqual(m.guest.phase, .stopped(.interrupted))
    }

    func testBadPacketAndChangedResultPreventCompletion() {
        var m = LocalMatch()
        m.begin()
        m.host.receive(Data([1,2]))
        XCTAssertEqual(m.host.phase, .stopped(.incompatible))
        let bad = KitchenWire.confirm(m.guest.stableTick, m.guest.stableDigest ^ 1)
        m.guest.receive(bad.encode(round: 1))
        XCTAssertEqual(m.guest.phase, .stopped(.mismatch))
    }

    func testChecksumCoversTheNextMovementAndBothTaskKinds() {
        let original = Shift(kitchen: ServiceBook.kitchen(8))
        var other = original
        other.chefs[1].stick = TilePoint(0, 1)
        XCTAssertNotEqual(original.fingerprint, other.fingerprint)
        other = original
        other.chefs[1].look = TilePoint(1, 0)
        XCTAssertNotEqual(original.fingerprint, other.fingerprint)
        other = original
        other.chefs[0].waypoints = [TilePoint(1, 0)]
        XCTAssertNotEqual(original.fingerprint, other.fingerprint)
        var a = original
        var b = original
        a.chefs[0].task = .walk(12)
        b.chefs[0].task = .use(12)
        XCTAssertNotEqual(a.fingerprint, b.fingerprint)
    }
}
