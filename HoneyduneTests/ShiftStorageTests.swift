import Foundation
import XCTest
@testable import Honeydune

final class ShiftStorageTests: XCTestCase {
    @MainActor private func desk() throws -> (SaveGame, Counter) {
        let dir = FileManager.default.temporaryDirectory.appending(path: "Reopen-\(UUID())")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock {try? FileManager.default.removeItem(at: dir)}
        let store = SaveGame(folder: dir)
        let desk = Counter(file: store)
        desk.prefs.effects = false
        desk.prefs.haptics = false
        desk.prefs.music = false
        desk.go(.kitchen)
        desk.save()
        return (store, desk)
    }

    @MainActor private func cook(_ d: RushDirector, seconds: Int) {
        for _ in 0..<seconds where d.playing {
            d.nudge()
            d.step(1)
        }
    }

    @MainActor func testBackgroundRestoreFreezesTheClockThenPaysOneReceipt() throws {
        let (store, owner) = try desk()
        let first = RushDirector(owner)
        first.start()
        cook(first, seconds: 23)
        XCTAssertGreaterThan(first.run.completed, 0)
        first.action(.stick(TilePoint(0.43, -0.9)))
        first.step(0.2)
        first.pause()
        let before = first.run.fingerprint
        let now = store.load(now: Counter.now)
        XCTAssertEqual(now.1, .clean)
        XCTAssertNotNil(now.0.usableShift)
        XCTAssertEqual(now.0.version, 10)
        let next = Counter(file: store)
        next.go(.kitchen)
        let reopened = RushDirector(next)
        XCTAssertTrue(reopened.returning)
        XCTAssertEqual(reopened.page, .pause)
        XCTAssertEqual(reopened.run.fingerprint, before)
        reopened.step(1)
        XCTAssertEqual(reopened.run.fingerprint, before)
        reopened.resume()
        XCTAssertFalse(reopened.returning)
        cook(reopened, seconds: 124)
        let receipt = try XCTUnwrap(reopened.settlement)
        XCTAssertEqual(receipt.id, 1)
        XCTAssertGreaterThan(receipt.tips, 0)
        let saved = store.load(now: Counter.now).0
        XCTAssertNil(saved.savedShift)
        XCTAssertEqual(saved.bakery.coins, owner.game.coins + receipt.tips)
        let fresh = Counter(file: store)
        fresh.go(.kitchen)
        XCTAssertEqual(RushDirector(fresh).page, .ready)
    }

    @MainActor func testUnexpectedExitRecoversTheMostRecentTenSecondCheckpoint() throws {
        let (store, owner) = try desk()
        let d = RushDirector(owner)
        d.start()
        cook(d, seconds: 25)
        let restored = Counter(file: store)
        restored.go(.kitchen)
        let recovered = RushDirector(restored)
        XCTAssertEqual(recovered.page, .pause)
        XCTAssertEqual(recovered.run.ticks, 1200)
        XCTAssertNil(restored.game.rush?.last)
        recovered.saveForLater()
        XCTAssertEqual(restored.area, .marina)
        XCTAssertNotNil(Counter(file: store).savedShift)
        restored.go(.kitchen)
        let second = RushDirector(restored)
        second.quitShift()
        XCTAssertEqual(restored.area, .marina)
        XCTAssertNil(Counter(file: store).savedShift)
    }

    @MainActor func testLastGoodSaveSurvivesLongFirstLessonAndRendererExit() throws {
        let (store, owner) = try desk()
        let d = RushDirector(owner)
        d.start()
        d.nudge()
        for _ in 0..<(SoloRecording.maxTicks / 60) {d.step(1)}
        XCTAssertTrue(d.run.intro)
        let good = try XCTUnwrap(owner.savedShift)
        XCTAssertEqual(good.duration, SoloRecording.maxTicks)
        for _ in 0..<12 {d.step(1)}
        d.pause()
        XCTAssertFalse(d.canKeepShift)
        XCTAssertEqual(owner.savedShift, good)
        d.launchError = "Could not draw this frame"
        d.leave()
        XCTAssertEqual(owner.area, .marina)
        let next = Counter(file: store)
        next.go(.kitchen)
        let returned = RushDirector(next)
        XCTAssertEqual(returned.page, .pause)
        XCTAssertEqual(returned.run.ticks, SoloRecording.maxTicks)
        XCTAssertEqual(returned.run.fingerprint, good.restore()?.0.fingerprint)
        returned.launchError = "Renderer unavailable"
        returned.leave()
        XCTAssertEqual(Counter(file: store).savedShift, good)
        next.go(.kitchen)
        RushDirector(next).quitShift()
        XCTAssertNil(Counter(file: store).savedShift)
    }

    @MainActor func testRestartDropsTheOldShiftAndPracticeNeverCreatesOne() throws {
        let (store, owner) = try desk()
        let d = RushDirector(owner)
        d.start()
        cook(d, seconds: 16)
        d.pause()
        XCTAssertNotNil(owner.savedShift)
        d.start()
        XCTAssertNil(Counter(file: store).savedShift)
        XCTAssertEqual(d.hud.served, 0)
        d.pause()
        d.quitShift()
        owner.go(.kitchen)
        let next = RushDirector(owner)
        next.style = .practice
        next.start()
        cook(next, seconds: 37)
        next.pause()
        XCTAssertFalse(next.canKeepShift)
        XCTAssertNil(Counter(file: store).savedShift)
    }

    @MainActor func testSavedOrderSurvivesSeparateTeamResultAndTwoNewWalletWrites() throws {
        let (store, owner) = try desk()
        let first = RushDirector(owner)
        first.start()
        cook(first, seconds: 30)
        first.pause()
        first.saveForLater()
        let saved = try XCTUnwrap(owner.savedShift)
        let result = KitchenReceipt(id: 1,kitchen: 2,served: 7,score: 938,chain: 7,links: 1,stars: 2,
                                    tips: 65,daily: nil,team: true)
        XCTAssertTrue(owner.finishKitchen(result, played: 80))
        owner.save()
        owner.save()
        let next = Counter(file: store)
        XCTAssertEqual(saved, next.savedShift)
        next.go(.kitchen)
        let d = RushDirector(next)
        XCTAssertEqual(d.run.fingerprint, first.run.fingerprint)
        d.resume()
        cook(d, seconds: 100)
        let pay = try XCTUnwrap(d.settlement)
        XCTAssertEqual(pay.id, 2)
        XCTAssertNil(pay.team)
        XCTAssertNil(next.savedShift)
        XCTAssertEqual(next.game.career.teamRecord?.shifts, 1)
        XCTAssertEqual(next.game.coins, 25 + result.tips + pay.tips)
    }

    @MainActor func testWriteFailureAtAutomaticSavePausesAndRetryReopensTheSameSecond() throws {
        let (store, owner) = try desk()
        let d = RushDirector(owner)
        d.start()
        let next = store.url((store.load(now: Counter.now).0.revision + 1) % 2)
        try FileManager.default.createDirectory(at: next, withIntermediateDirectories: false)
        cook(d, seconds: 15)
        XCTAssertEqual(d.page, .pause)
        XCTAssertEqual(owner.diskStatus, .unavailable)
        XCTAssertEqual(d.run.ticks, 600)
        d.resume()
        XCTAssertFalse(d.playing)
        try FileManager.default.removeItem(at: next)
        owner.retryStorage()
        let check = try XCTUnwrap(Counter(file: store).savedShift?.restore())
        XCTAssertEqual(check.0.fingerprint, d.run.fingerprint)
        XCTAssertEqual(owner.diskStatus, .clean)
    }

    @MainActor func testBakeryBackupStaysPortableAndReplacesPendingSoloGame() throws {
        let (store, owner) = try desk()
        let d = RushDirector(owner)
        d.start()
        cook(d, seconds: 29)
        d.pause()
        d.saveForLater()
        XCTAssertNotNil(owner.savedShift)
        let backup = try BakeryBackup(owner.game)
        let contents = try JSONSerialization.jsonObject(with: backup.encode())
        XCTAssertFalse(try XCTUnwrap(contents as? [String:Any]).keys.contains("savedShift"))
        try owner.restore(backup)
        XCTAssertNil(owner.savedShift)
        XCTAssertNil(Counter(file: store).savedShift)
    }

    func testOnlyAppConfiguredDomainsCanSupplyPublicLinks() throws {
        for value in ["", "$(HONEYDUNE_PUBLIC_HOST)", "example.com/other", "file://local",
                      "http://example.com", "example.com?email=name", "name@example.com", "-example.com",
                      "127.0.0.1", "example..com", "example.com:80", "example.com\n", "example.com."] {
            XCTAssertNil(PublisherLinks(value), value)
        }
        XCTAssertNil(PublisherLinks(nil))
        let links = try XCTUnwrap(PublisherLinks("kitchen-2.example.com"))
        XCTAssertEqual(links.privacy, "https://kitchen-2.example.com/privacy/")
        XCTAssertEqual(links.support, "https://kitchen-2.example.com/support/")
    }

    func testOptionalBadRecordingCannotLoseAnOtherwiseValidBakery() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "Old-\(UUID())")
        defer {try? FileManager.default.removeItem(at: dir)}
        let store = SaveGame(folder: dir)
        let game = Bakery(now: 1_790_000_000)
        try store.save(SavedGame(bakery: game, version: 9, revision: 1))
        let old = store.load(now: 1_790_000_000)
        XCTAssertEqual(old.1, .clean)
        XCTAssertEqual(old.0.version, 9)
        XCTAssertNil(old.0.savedShift)
        let saved = SavedGame(bakery: game, revision: 2)
        let data = try JSONEncoder().encode(saved)
        var raw = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String:Any])
        raw["savedShift"] = ["format": 1000,"level": 99]
        try JSONSerialization.data(withJSONObject: raw).write(to: store.url(0))
        let read = store.load(now: 1_790_000_000)
        XCTAssertEqual(read.1, .clean)
        XCTAssertEqual(read.0.revision, 2)
        XCTAssertEqual(read.0.bakery, game)
        XCTAssertNil(read.0.usableShift)
    }
}
