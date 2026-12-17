import Foundation
import XCTest
@testable import Honeydune

/// Ordered in-memory transport. No calls to Game Center or an external service.
@MainActor private final class JoinedPipe: RushTransport {
    weak var other: JoinedPipe?
    private var early = [PipeNote]()
    private var sink: (@MainActor (PipeNote) -> Void)?
    private(set) var closed = false

    func listen(_ receive: @escaping @MainActor (PipeNote) -> Void) {
        if closed {receive(.disconnected);return}
        sink = receive
        let batch = early
        early = []
        for item in batch {receive(item)}
    }

    private func put(_ note: PipeNote) {
        if let sink {sink(note)} else {early.append(note)}
    }

    func send(_ data: Data, reliable: Bool) {
        if !closed {other?.put(.data(data))}
    }

    func disconnect() {
        guard !closed else {return}
        closed = true
        let partner = other
        other = nil
        put(.disconnected)
        sink = nil
        partner?.disconnect()
    }

    static func pair() -> (JoinedPipe, JoinedPipe) {
        let a = JoinedPipe()
        let b = JoinedPipe()
        a.other = b
        b.other = a
        return (a, b)
    }
}

final class TeamDirectorTests: XCTestCase {
    @MainActor private struct Match {
        let a: RushDirector
        let b: RushDirector
        let first: Saved
        let second: Saved

        struct Saved {
            let file: SaveGame
            let original: Bakery
        }

        func frames(_ count: Int) {
            for _ in 0..<count {
                a.updateOnline(1.0 / 30)
                b.updateOnline(1.0 / 30)
            }
        }

        func start(file: StaticString = #filePath, line: UInt = #line) {
            frames(15)
            XCTAssertEqual(a.page, .pairing, file: file, line: line)
            XCTAssertEqual(b.page, .pairing, file: file, line: line)
            a.teamReady()
            frames(10)
            XCTAssertEqual(b.team?.partnerReady, true, file: file, line: line)
            XCTAssertEqual(b.team?.ready, false, file: file, line: line)
            b.teamReady()
            frames(108)
            XCTAssertTrue(a.playing && b.playing, file: file, line: line)
        }

        func finish(file: StaticString = #filePath, line: UInt = #line) {
            for tick in 0..<(a.kitchen.seconds * 30 + 130) {
                if tick % 15 == 0 {
                    a.nudge()
                    b.nudge()
                }
                frames(1)
                if a.page == .result && b.page == .result {break}
            }
            XCTAssertEqual(a.page, .result, file: file, line: line)
            XCTAssertEqual(b.page, .result, file: file, line: line)
            XCTAssertGreaterThan(a.hud.served, 3, file: file, line: line)
            XCTAssertEqual(a.hud.score, b.hud.score, file: file, line: line)
            XCTAssertEqual(a.hud.served, b.hud.served, file: file, line: line)
        }
    }

    @MainActor private func make() throws -> Match {
        func player(_ offset: Int) throws -> (RushDirector, Match.Saved) {
            let folder = FileManager.default.temporaryDirectory.appending(path: "Team-\(UUID())")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            addTeardownBlock {try? FileManager.default.removeItem(at: folder)}
            let file = SaveGame(folder: folder)
            let counter = Counter(file: file)
            counter.prefs.haptics = false
            counter.prefs.music = false
            counter.prefs.effects = false
            counter.game.earn(offset)
            counter.go(.kitchen, online: true)
            counter.save()
            let d = RushDirector(counter)
            if TeamLobby.available {XCTAssertEqual(d.page, .lobby)}
            XCTAssertEqual(counter.diskStatus, .clean)
            return (d, Match.Saved(file: file, original: counter.game))
        }
        let (a, first) = try player(0)
        let (b, second) = try player(150)
        let (left, right) = JoinedPipe.pair()
        a.bind(left)
        b.bind(right)
        return Match(a: a, b: b, first: first, second: second)
    }

    @MainActor func testEachChefControlsOnlyOneSeatAndHintsArePrivate() throws {
        let m = try make()
        m.start()
        defer {m.a.stopMatching();m.b.stopMatching()}
        let seat = try XCTUnwrap(m.a.team?.seat)
        XCTAssertEqual(m.a.hud.chosen, seat)
        XCTAssertEqual(m.b.hud.chosen, 1 - seat)
        m.a.toggleChef()
        m.b.toggleChef()
        m.a.showRecipes()
        m.b.showMap()
        XCTAssertEqual(m.a.hud.chosen, seat)
        XCTAssertEqual(m.b.hud.chosen, 1 - seat)
        XCTAssertTrue(m.a.playing && m.b.playing)
        m.a.action(.pass)
        m.frames(12)
        XCTAssertEqual(m.a.hud.message, "Pick up food before you pass.")
        XCTAssertNil(m.b.hud.message)
        m.b.signal(3)
        m.frames(12)
        XCTAssertEqual(m.a.team?.signal, 3)
        XCTAssertNil(m.b.team?.signal)
    }

    @MainActor func testAStoppedMatchLeavesBothBakeriesAloneAndSoloStillWorks() throws {
        let m = try make()
        m.start()
        for _ in 0..<25 {m.a.nudge();m.b.nudge();m.frames(17)}
        XCTAssertGreaterThan(m.a.hud.served, 0)
        m.a.leave()
        m.frames(4)
        XCTAssertEqual(m.a.desk.area, .marina)
        XCTAssertEqual(m.b.page, .lost)
        XCTAssertNil(m.b.settlement)
        XCTAssertEqual(m.a.desk.game, m.first.original)
        XCTAssertEqual(m.b.desk.game, m.second.original)
        m.b.solo()
        XCTAssertNil(m.b.team)
        XCTAssertEqual(m.b.page, .ready)
        m.b.start()
        m.b.toggleChef()
        XCTAssertEqual(m.b.hud.chosen, 1)
        XCTAssertTrue(m.b.hud.intro)
    }

    @MainActor func testJointShiftPaysDifferentWalletsOnceAndKeepsSoloStarsSeparate() throws {
        let m = try make()
        m.start()
        m.finish()
        m.frames(175)
        let receipt = try XCTUnwrap(m.a.settlement)
        XCTAssertEqual(m.b.settlement, receipt)
        XCTAssertEqual(receipt.team, true)
        XCTAssertGreaterThan(receipt.tips, 0)
        for (d, save) in [(m.a,m.first), (m.b,m.second)] {
            XCTAssertFalse(d.haveBonus || d.canAdvance || d.endsWithAd)
            XCTAssertFalse(d.desk.claimKitchen(receipt))
            d.recoverResult()
            d.doubleTips()
            d.next()
            XCTAssertEqual(d.page, .result)
            XCTAssertEqual(d.desk.game.coins, save.original.coins + receipt.tips)
            let book = d.desk.game.career
            XCTAssertTrue(book.valid)
            XCTAssertEqual(book.stars, 0)
            XCTAssertEqual(book.latest, 1)
            XCTAssertEqual(book.teamRecord?.shifts, 1)
            XCTAssertEqual(book.teamRecord?.score, receipt.score)
            XCTAssertEqual(book.totalDishes, receipt.served)
            XCTAssertEqual(book.lifetimeTips, receipt.tips)
            XCTAssertEqual(Counter(file: save.file).game, d.desk.game)
        }
        m.a.teamReplay()
        m.frames(8)
        XCTAssertEqual(m.b.team?.partnerAgain, true)
        m.b.teamReplay()
        m.frames(11)
        XCTAssertEqual(m.a.page, .pairing)
        XCTAssertEqual(m.b.page, .pairing)
        XCTAssertEqual(m.a.kitchen.id, 3)
        XCTAssertNil(m.a.settlement)
        XCTAssertNil(m.b.settlement)
        m.start()
        m.finish()
        XCTAssertEqual(m.a.settlement?.id, 2)
        XCTAssertEqual(m.b.desk.game.career.teamRecord?.shifts, 2)
        let committed = m.b.desk.game
        m.a.leave()
        m.frames(8)
        XCTAssertEqual(m.b.page, .result)
        XCTAssertEqual(m.b.team?.left, true)
        XCTAssertEqual(m.b.team?.canRepeat, false)
        XCTAssertEqual(m.b.desk.game, committed)
        m.b.newSearch()
        XCTAssertNil(m.b.linkID)
        XCTAssertEqual(m.b.page, .lobby)
    }

    @MainActor func testOneFailedWriteCanRecoverWithoutChangingTheOtherWallet() throws {
        let m = try make()
        m.start()
        let file = m.first.file
        let next = file.url((file.load(now: Counter.now).0.revision + 1) % 2)
        if FileManager.default.fileExists(atPath: next.path) {try FileManager.default.removeItem(at: next)}
        try FileManager.default.createDirectory(at: next, withIntermediateDirectories: false)
        m.finish()
        XCTAssertEqual(m.a.desk.diskStatus, .unavailable)
        XCTAssertEqual(m.b.desk.diskStatus, .clean)
        XCTAssertNil(m.a.settlement)
        let receipt = try XCTUnwrap(m.b.settlement)
        let committed = m.b.desk.game
        XCTAssertEqual(m.a.desk.game.coins, m.first.original.coins + receipt.tips)
        try FileManager.default.removeItem(at: next)
        m.a.desk.retryStorage()
        m.a.recoverResult()
        m.a.recoverResult()
        m.frames(45)
        XCTAssertEqual(m.a.settlement, receipt)
        XCTAssertEqual(Counter(file: file).game.coins, m.first.original.coins + receipt.tips)
        XCTAssertEqual(m.b.desk.game, committed)
        m.a.stopMatching()
        m.b.stopMatching()
    }

    @MainActor func testBackgroundWriteFailureWhileFinalAcknowledgementIsInTransit() throws {
        let m = try make()
        m.start()
        defer {m.a.stopMatching();m.b.stopMatching()}
        let firstHosts = m.a.team?.seat == 0
        let host = firstHosts ? m.a : m.b
        let peer = firstHosts ? m.b : m.a
        let save = firstHosts ? m.first : m.second
        host.desk.setActive(true)
        for tick in 0..<(host.kitchen.seconds * 30 + 120) {
            if tick % 15 == 0 {host.nudge(); peer.nudge()}
            host.updateOnline(1.0 / 30)
            peer.updateOnline(1.0 / 30)
            if host.team?.phase == .checking {break}
        }
        XCTAssertEqual(host.team?.phase, .checking)
        let paid = try XCTUnwrap(peer.settlement)
        XCTAssertGreaterThan(paid.tips, 0)
        XCTAssertNil(host.settlement)
        let url = save.file.url((save.file.load(now: Counter.now).0.revision + 1) % 2)
        if FileManager.default.fileExists(atPath: url.path) {try FileManager.default.removeItem(at: url)}
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        host.desk.setActive(false)
        XCTAssertEqual(host.desk.diskStatus, .unavailable)
        host.pause()
        m.frames(12)
        XCTAssertEqual(host.page, .result)
        XCTAssertNil(host.settlement)
        XCTAssertTrue(host.desk.unsavedKitchen)
        XCTAssertEqual(host.desk.game.coins, save.original.coins + paid.tips)
        try FileManager.default.removeItem(at: url)
        host.desk.retryStorage()
        host.recoverResult()
        host.recoverResult()
        m.frames(45)
        XCTAssertEqual(host.settlement, paid)
        XCTAssertEqual(host.desk.game.career.teamRecord?.shifts, 1)
        XCTAssertEqual(Counter(file: save.file).game.coins, save.original.coins + paid.tips)
        XCTAssertEqual(peer.settlement, paid)
        XCTAssertFalse(host.desk.unsavedKitchen)
    }

    @MainActor func testSharedPauseRequiresBothPlayersToResume() throws {
        let m = try make()
        m.start()
        m.a.pause()
        m.b.pause()
        m.frames(15)
        let before = m.a.run.elapsed
        m.a.resume()
        m.frames(90)
        XCTAssertEqual(m.a.page, .teamWait)
        XCTAssertEqual(m.b.page, .teamWait)
        XCTAssertEqual(m.a.run.elapsed, before)
        m.b.resume()
        m.frames(90)
        XCTAssertTrue(m.a.playing && m.b.playing)
        XCTAssertGreaterThan(m.a.run.elapsed, before)
        m.a.stopMatching()
        m.b.stopMatching()
    }

    @MainActor func testInvalidInvitationIsRejectedBeforeStartingAnyNetworkRequest() {
        #if !HONEYDUNE_APP_STORE
        let lobby = TeamLobby()
        lobby.join("A bakery address")
        if case .error = lobby.state {} else {XCTFail("Invalid invitation accepted")}
        XCTAssertFalse(lobby.busy)
        XCTAssertNil(lobby.pull())
        lobby.cancel()
        XCTAssertEqual(lobby.state, .idle)
        #endif
    }
}
