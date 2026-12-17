import XCTest
@testable import Honeydune

final class BackupTests: XCTestCase {
    private let time: TimeInterval = 240_000

    private func freshFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Honeydune-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    func testVersionOneHandDrawingSurvivesARewriteAndRecovery() throws {
        let game = Bakery(now: time, seed: 19)
        let disk = try SaveGame(folder: freshFolder())
        let encoder = JSONEncoder()
        let original = try encoder.encode(SavedGame(bakery: game, version: 1, revision: 5))
        var first = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
        var old = try XCTUnwrap(first["bakery"] as? [String: Any])
        let ribbon: [String: Any] = ["color": 3, "points": [512500, 615000]]
        old["cookies"] = ["finished": ["0": ["ribbons": [ribbon]]], "drafts": [:]] as [String: Any]
        first["bakery"] = old
        try JSONSerialization.data(withJSONObject: first).write(to: disk.url(1))
        let previous = disk.load(now: time)
        XCTAssertEqual(previous.1, .clean)
        let signature = try XCTUnwrap(previous.0.bakery.album.signature)
        XCTAssertEqual(signature.ribbons.first, Ribbon(color: .mint, points: [.center, Crumb(0.6,0.6)]))
        let current = SavedGame(bakery: previous.0.bakery, revision: 6)
        try disk.save(current)
        let output = try String(contentsOf: disk.url(0), encoding: .utf8)
        XCTAssertTrue(output.contains("pointBytes"))
        let next = disk.load(now: time)
        XCTAssertEqual(next.0, current)
        XCTAssertEqual(next.0.version, SavedGame.currentVersion)
        try Data("partial".utf8).write(to: disk.url(0))
        XCTAssertEqual(disk.load(now: time).1, .recovered)
        XCTAssertEqual(disk.load(now: time).0, previous.0)
    }

    func testCompactRibbonRejectsInvalidLengthsAndAmbiguousData() throws {
        let data = Data(repeating: 0x01, count: (Cookie.maxPoints + 1) * 4).base64EncodedString()
        for payload in ["", "broken!", "AA==", "AAAB", data] {
            let json = try JSONSerialization.data(withJSONObject: ["color": 1, "pointBytes": payload] as [String: Any])
            XCTAssertThrowsError(try JSONDecoder().decode(Ribbon.self, from: json))
        }
        let ambiguous: [String: Any] = ["color": 1, "points": [512500], "pointBytes": "9NEHAA=="]
        XCTAssertThrowsError(try JSONDecoder().decode(Ribbon.self, from: JSONSerialization.data(withJSONObject: ambiguous)))
        var record = Bakery(now: time)
        let largest = Cookie(ribbons: [Ribbon(color: .cocoa, points: Array(repeating: .center, count: Cookie.maxPoints))])
        XCTAssertTrue(record.keepDraft(largest, for: nil))
        let backup = try BakeryBackup(record).encode()
        let reloaded = try BakeryBackup.decode(backup)
        XCTAssertEqual(reloaded.bakery, record)
        XCTAssertLessThan(backup.count, 15_000)
    }

    func testBackupIsBoundedVersionedAndContainsOnlyTheBakery() throws {
        var game = Bakery(now: time)
        XCTAssertTrue(game.rename("Bun & Co"))
        XCTAssertNotNil(game.serve(game.orders[1], now: time))
        let data = try BakeryBackup(game).encode()
        var record = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(record.keys), ["bakery", "product", "version"])
        let url = try freshFolder().appending(path: "A copy.json")
        try data.write(to: url)
        XCTAssertEqual(try BakeryBackup.read(from: url).bakery, game)
        record["version"] = 9_991
        XCTAssertThrowsError(try BakeryBackup.decode(JSONSerialization.data(withJSONObject: record))) { error in
            XCTAssertEqual(error as? BakeryBackup.Failure, .newerVersion)
        }
        record["version"] = 1
        record["product"] = "different game"
        XCTAssertThrowsError(try BakeryBackup.decode(JSONSerialization.data(withJSONObject: record)))
        let huge = Data(repeating: 255, count: BakeryBackup.byteLimit + 1)
        try huge.write(to: url)
        XCTAssertThrowsError(try BakeryBackup.read(from: url)) { error in
            XCTAssertEqual(error as? BakeryBackup.Failure, .tooLarge)
        }
        XCTAssertThrowsError(try BakeryBackup.read(from: url.deletingLastPathComponent()))
        game.plates = []
        XCTAssertThrowsError(try BakeryBackup(game))
    }

    func testCannotImportALetterGiftWithAnUnfinishedDesign() throws {
        var game = Bakery(now: time, seed: 62)
        game.letters.insert(.fox)
        var design = Cookie()
        design.stamp(Regular.fox.pattern, in: .mint)
        XCTAssertNotNil(game.deliver(design, for: .fox))
        var wrapper = try XCTUnwrap(JSONSerialization.jsonObject(with: BakeryBackup(game).encode()) as? [String: Any])
        var shop = try XCTUnwrap(wrapper["bakery"] as? [String: Any])
        let unrelated = Cookie(ribbons: [Ribbon(color: .mint, points: [.center])])
        let cookie = try JSONSerialization.jsonObject(with: JSONEncoder().encode(unrelated))
        shop["cookies"] = ["finished": ["1": cookie], "drafts": [:]] as [String: Any]
        wrapper["bakery"] = shop
        let data = try JSONSerialization.data(withJSONObject: wrapper)
        XCTAssertThrowsError(try BakeryBackup.decode(data))
    }

    @MainActor func testRestoreKeepsPhoneOptionsAndOffersOnePersistentUndo() throws {
        let disk = try SaveGame(folder: freshFolder())
        let desk = Counter(file: disk)
        desk.prefs.language = .ar
        desk.prefs.music = false
        desk.prefs.largeControls = true
        desk.game.rename("My shop")
        desk.save()
        let original = desk.game
        var other = Bakery(now: Counter.now - 13 * 3600)
        other.levels[Upgrade.runner.id] = 1
        other.rename("Another town")
        let saved = try BakeryBackup(other)
        desk.page = .backups
        try desk.restore(saved)
        XCTAssertNil(desk.page)
        XCTAssertEqual(desk.game.coins, 25 + 960)
        XCTAssertEqual(desk.game.street?.name, "Another town")
        XCTAssertEqual(desk.previousBakery()?.bakery, original)
        let reopened = Counter(file: disk)
        XCTAssertEqual(reopened.prefs, desk.prefs)
        XCTAssertEqual(reopened.game, desk.game)
        XCTAssertEqual(reopened.game.settle(now: Counter.now), 0)
        let previous = try XCTUnwrap(reopened.previousBakery())
        try reopened.restore(previous)
        XCTAssertEqual(reopened.game.street?.name, "My shop")
        XCTAssertEqual(reopened.previousBakery()?.bakery.coins, 985)
        XCTAssertEqual(reopened.prefs, desk.prefs)
        reopened.reset()
        XCTAssertNil(reopened.previousBakery())
        XCTAssertNil(Counter(file: disk).game.street?.name)
    }

    @MainActor func testCorruptPairCanBeRestoredWithoutTouchingItBeforeConfirmation() throws {
        let disk = try SaveGame(folder: freshFolder())
        for i in 0...1 { try Data("bad\(i)".utf8).write(to: disk.url(i)) }
        let desk = Counter(file: disk)
        XCTAssertEqual(desk.diskStatus, .damaged)
        desk.setActive(true)
        desk.save()
        for i in 0...1 { XCTAssertEqual(try Data(contentsOf: disk.url(i)), Data("bad\(i)".utf8)) }
        var b = Bakery(now: Counter.now)
        XCTAssertNotNil(b.serve(b.orders[0], now: Counter.now))
        try desk.restore(BakeryBackup(b))
        XCTAssertEqual(desk.diskStatus, .clean)
        XCTAssertEqual(disk.load(now: Counter.now).1, .clean)
        XCTAssertEqual(desk.game.served, 1)
        XCTAssertEqual(desk.game.coins, 33)
    }

    @MainActor func testFutureVersionBlocksOlderAutosaveResetAndRestore() throws {
        let disk = try SaveGame(folder: freshFolder())
        var original = Bakery(now: Counter.now - 120)
        XCTAssertNotNil(original.serve(original.orders[2], now: Counter.now))
        try disk.save(SavedGame(bakery: original, revision: 1))
        let untouched = try Data(contentsOf: disk.url(1))
        // The newer game may contain fields the old decoder can't understand.
        let future = Data(#"{"version":999,"bakery":{"unknown":true}}"#.utf8)
        try future.write(to: disk.url(0))
        let desk = Counter(file: disk)
        XCTAssertEqual(desk.diskStatus, .newerVersion)
        desk.setActive(true)
        desk.reset()
        desk.save()
        desk.retryStorage()
        XCTAssertThrowsError(try desk.restore(BakeryBackup(original)))
        XCTAssertEqual(desk.diskStatus, .newerVersion)
        XCTAssertNil(desk.nextDeadline)
        XCTAssertEqual(try Data(contentsOf: disk.url(1)), untouched)
        XCTAssertEqual(try Data(contentsOf: disk.url(0)), future)
        XCTAssertNil(desk.previousBakery())
    }

    @MainActor func testTemporaryReadFailureWaitsForRetry() throws {
        let disk = try SaveGame(folder: freshFolder())
        var b = Bakery(now: Counter.now)
        XCTAssertTrue(b.rename("Fig & Fern"))
        try disk.save(SavedGame(bakery: b, revision: 2))
        let original = try Data(contentsOf: disk.url(0))
        try FileManager.default.createDirectory(at: disk.url(1), withIntermediateDirectories: false)
        let desk = Counter(file: disk)
        XCTAssertEqual(desk.diskStatus, .cannotRead)
        desk.setActive(true)
        desk.save()
        desk.reset()
        XCTAssertEqual(try Data(contentsOf: disk.url(0)), original)
        try FileManager.default.removeItem(at: disk.url(1))
        desk.retryStorage()
        XCTAssertEqual(desk.diskStatus, .clean)
        XCTAssertEqual(desk.game.street?.name, "Fig & Fern")
        XCTAssertEqual(disk.load(now: Counter.now).0.revision, 3)
    }

    @MainActor func testRecoveredAutosaveWaitsForAcknowledgement() throws {
        let disk = try SaveGame(folder: freshFolder())
        var b = Bakery(now: Counter.now)
        XCTAssertNotNil(b.serve(b.orders[1], now: Counter.now))
        try disk.save(SavedGame(bakery: b, revision: 1))
        let fragment = Data("incomplete JSON".utf8)
        try fragment.write(to: disk.url(0))
        let desk = Counter(file: disk)
        XCTAssertEqual(desk.diskStatus, .recovered)
        desk.setActive(true)
        desk.save()
        XCTAssertEqual(try Data(contentsOf: disk.url(0)), fragment)
        desk.retryStorage()
        XCTAssertEqual(desk.diskStatus, .clean)
        XCTAssertEqual(Counter(file: disk).game, b)
        XCTAssertEqual(disk.load(now: Counter.now).0.revision, 2)
    }
}
