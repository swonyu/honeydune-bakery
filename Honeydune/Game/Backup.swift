import Foundation

/// Files carry the bakery only. A receiving device keeps its own language,
/// sound, accessibility settings and local save sequence.
struct BakeryBackup: Equatable, Codable, Sendable {
    enum Failure: Error { case invalid, tooLarge, newerVersion }
    static let byteLimit = 1_048_576
    private static let signature = "com.honeydune.bakery.backup"
    private let product: String
    private let version: Int
    let bakery: Bakery

    init(_ game: Bakery) throws {
        product = Self.signature
        version = SavedGame.currentVersion
        bakery = game
        try check()
    }

    private func check() throws {
        guard product == Self.signature else { throw Failure.invalid }
        guard version <= SavedGame.currentVersion else { throw Failure.newerVersion }
        let file = SavedGame(bakery: bakery, version: version)
        guard file.readable,
              bakery.day < 1_000_000_000, bakery.nextID < 1_000_000_000_000,
              bakery.coins <= 999_999_999_999, bakery.earned <= 999_999_999_999,
              bakery.perfect <= bakery.batches, bakery.dayPerfect <= bakery.perfect,
              bakery.dayServed <= bakery.served, bakery.dayIncome <= bakery.earned,
              !bakery.crowned || (bakery.branches == 5 && bakery.localServed[4] >= 24),
              !bakery.localServed.dropFirst(bakery.branches).contains(where: { $0 > 0 })
        else { throw Failure.invalid }
    }

    func encode() throws -> Data {
        try check()
        let json = try JSONEncoder().encode(self)
        guard json.count <= Self.byteLimit else { throw Failure.tooLarge }
        return json
    }

    static func decode(_ data: Data) throws -> BakeryBackup {
        guard data.count <= byteLimit else { throw Failure.tooLarge }
        let backup = try JSONDecoder().decode(Self.self, from: data)
        try backup.check()
        return backup
    }

    static func contents(of url: URL) throws -> Data {
        guard url.isFileURL, try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw Failure.invalid
        }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var bytes = Data()
        while let part = try file.read(upToCount: byteLimit + 1 - bytes.count), !part.isEmpty {
            bytes.append(part)
            guard bytes.count <= byteLimit else { throw Failure.tooLarge }
        }
        return bytes
    }

    static func read(from url: URL) throws -> BakeryBackup {
        try decode(contents(of: url))
    }
}

extension SavedGame {
    // Revalidate a cookie gift when loading from disk. This is more expensive than
    // the structural checks needed after a single sale or a new stroke.
    var readable: Bool {
        guard valid else { return false }
        let album = bakery.album
        for guest in bakery.letters {
            if let gift = album.cookie(for: guest), !gift.matches(guest.pattern) { return false }
        }
        return true
    }
}

/// A committed save identifies the file containing its undo copy. A new
/// restore fills the inactive file first, so the live undo stays readable if
/// either write fails or iOS stops the process between the two writes.
enum UndoSlot: String, Codable, CaseIterable {
    case primary, alternate
    var next: Self { self == .primary ? .alternate : .primary }
    var filename: String {
        self == .primary ? "previous-bakery.json" : "previous-alternate.json"
    }
}

extension SaveGame {
    func undoSelection(for snapshot: SavedGame, status: Status) -> UndoSlot? {
        if status == .damaged {
            // A player with two damaged autosaves can still open the undo file.
            return UndoSlot.allCases.first(where: { previousBakery(at: $0) != nil })
        }
        // Versions 1 through 5 stored the only undo in the primary file.
        return snapshot.version < 6 ? .primary : snapshot.undoSlot
    }

    func previousBakery(at slot: UndoSlot) -> BakeryBackup? {
        try? BakeryBackup.read(from: folder.appending(path: slot.filename))
    }

    func keepPrevious(_ current: Bakery, at slot: UndoSlot) throws {
        let data = try BakeryBackup(current).encode()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: folder.appending(path: slot.filename), options: .atomic)
    }

    func forgetPrevious(at slot: UndoSlot) throws {
        let url = folder.appending(path: slot.filename)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }
}
