import Foundation

struct Preferences: Codable, Equatable {
    var language: Language = .en
    var music = true
    var effects = true
    var haptics = true
    var gentleMotion = false
    var relaxedTiming: Bool?
    var largeControls: Bool?
    var previewAdFree: Bool?
    var kitchenGuides: Bool?
    var leftHanded: Bool?
}

struct SavedGame: Codable, Equatable {
    var bakery: Bakery
    var preferences = Preferences()
    static let currentVersion = 10
    var version = Self.currentVersion
    var revision: Int = 0
    var undoSlot: UndoSlot?
    var savedShift: SoloSave?

    var usableShift: SoloSave? {
        guard version >= 10, let savedShift, let level = savedShift.level else {return nil}
        if let day = savedShift.day {
            return RushLedger.dailyKitchen(on: day) == level ? savedShift : nil
        }
        return bakery.career.allows(level) ? savedShift : nil
    }

    var valid: Bool {
        let b = bakery
        guard (1...Self.currentVersion).contains(version), (0...1_000_000_000_000_000).contains(revision),
              (1...5).contains(b.branches), b.district.id < b.branches, (4...6).contains(b.unlocked),
              b.branches == 1 || b.unlocked == 6,
              (1...1_000_000_000).contains(b.day), (1...20).contains(b.dayGoal),
              (0...b.dayGoal).contains(b.dayServed),
              b.paidThrough.isFinite, abs(b.paidThrough) < 100_000_000_000,
              b.plates.count == Treat.allCases.count, b.levels.count == Upgrade.allCases.count,
              b.visits.count == Regular.allCases.count, b.localServed.count == District.allCases.count,
              b.unread.isSubset(of: b.letters),
              b.album.valid(for: b.letters),
              b.orders.count == 3, Set(b.orders.map(\.guest)).count == 3,
              Set(b.orders.map(\.id)).count == 3,
              (3...1_000_000_000_000).contains(b.nextID) else { return false }
        let counts = [b.coins, b.earned, b.served, b.perfect, b.batches, b.dayIncome, b.dayPerfect] + b.visits + b.localServed
        guard counts.allSatisfy({ (0...1_000_000_000_000_000).contains($0) }),
              Upgrade.allCases.allSatisfy({ (0...$0.costs.count).contains(b.level($0)) }),
              b.decorations.allSatisfy({ $0.decor && b.level($0) > 0 }),
              b.visits.reduce(0,+) == b.served, b.localServed.reduce(0,+) == b.served else { return false }
        if undoSlot != nil, version < 6 { return false }
        if let stand = b.stand, version < 3 || !stand.valid(in: b) { return false }
        if let harbor = b.harbor, version < 4 || !harbor.valid(in: b) { return false }
        if b.receipts != nil, version < 5 || !b.validSlips { return false }
        if let paper = b.paperChoice, version < 5 || paper.id > b.level(.apron) { return false }
        if let street = b.street, !street.isValid(in: b) { return false }
        if let photo = b.picnic {
            guard b.crowned, photo.day > 0, photo.day <= b.day,
                  photo.orders > 0, photo.orders <= b.served else { return false }
            if let sign = photo.sign, sign.isBlank || !sign.isValid { return false }
            if let name = photo.name, name.isEmpty || name != ShopStreet.signText(name) { return false }
        }
        for plate in b.plates {
            guard (0...b.capacity).contains(plate.stock) else { return false }
            if let batch = plate.batch {
                guard (1...b.capacity).contains(batch.quantity), (0.5...30).contains(batch.duration),
                      batch.start.isFinite, abs(batch.start) < 100_000_000_000 else { return false }
            }
        }
        if let stamp = b.previousClock, !stamp.isFinite || stamp <= b.paidThrough || abs(stamp) >= 100_000_000_000 { return false }
        for (key, slip) in b.boxes ?? [:] {
            guard let site = District(rawValue: key), key < b.branches, b.unlocked == 6,
                  slip.isValid(at: site, today: b.day) else { return false }
        }
        if b.rush?.teamRecord != nil && version<9 {return false}
        if let rush = b.rush, version < 8 || !rush.valid || rush.lifetimeTips > b.earned { return false }
        if let bonuses = b.bonuses {
            guard version >= 7, !bonuses.isEmpty,
                  !bonuses.contains(.closing) || b.awaitingChoice,
                  !bonuses.contains(.team) || b.passiveRate > 0,
                  !bonuses.contains(.box) || b.boxes?.values.contains(where: { $0.lastDay == b.day && $0.shipped > 0 }) == true,
                  !bonuses.contains(.voyage) || (b.crowned && !b.port.completed.isEmpty),
                  bonuses.isDisjoint(with: [.tips, .trays]) || b.served > 0 else { return false }
        }
        var queues = b.waiting ?? [:]
        guard queues[b.district.id] == nil else { return false }
        queues[b.district.id] = b.orders
        var tickets: Set<Int> = []
        var clues: Set<Regular> = []
        for (location, queue) in queues {
            guard let branch = District(rawValue: location), location < b.branches,
                  queue.count == 3, Set(queue.map(\.guest)).count == 3,
                  queue.filter(\.isRiddle).count <= 1 else { return false }
            let menu = branch.menu.prefix(b.unlocked)
            for order in queue {
                guard (0..<b.nextID).contains(order.id), tickets.insert(order.id).inserted,
                      (1...3).contains(order.treats.count), (!order.answered || order.isRiddle),
                      Set(order.treats).count == order.treats.count,
                      order.treats.allSatisfy({ menu.contains($0) }) else { return false }
                if order.isRiddle {
                    guard order.treats == [order.guest.favorite], !b.letters.contains(order.guest),
                          clues.insert(order.guest).inserted else { return false }
                }
            }
        }
        return true
    }
}

struct SaveGame {
    enum Status: Equatable {
        case clean, recovered, damaged, unavailable, newerVersion, cannotRead

        // A successful read is required before any automatic save.
        var protectsFiles: Bool { self == .damaged || self == .newerVersion || self == .cannotRead }
        var canReplace: Bool { self != .newerVersion && self != .cannotRead }
    }

    private struct Header: Decodable { let version: Int }
    let folder: URL
    private let disk = FileManager.default
    init(folder: URL = URL.applicationSupportDirectory.appending(path: "Honeydune", directoryHint: .isDirectory)) {
        self.folder = folder
    }
    func url(_ index: Int) -> URL { folder.appending(path: "counter-\(index).json") }

    func load(now: TimeInterval) -> (SavedGame, Status) {
        var records = [SavedGame]()
        var damaged = false
        let blank = SavedGame(bakery: Bakery(now: now))
        let decoder = JSONDecoder()
        for i in 0...1 {
            let file = url(i)
            let data: Data
            do {
                data = try BakeryBackup.contents(of: file)
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
                continue
            } catch BakeryBackup.Failure.tooLarge {
                damaged = true
                continue
            } catch {
                // An unreadable file may be temporarily protected by iOS. Don't
                // write an empty or older game over it, even when the other slot is good.
                return (blank, .cannotRead)
            }
            if let header = try? decoder.decode(Header.self, from: data), header.version > SavedGame.currentVersion {
                return (blank, .newerVersion)
            }
            guard let game = try? decoder.decode(SavedGame.self, from: data), game.readable else {
                damaged = true
                continue
            }
            records.append(game)
        }
        if let latest = records.max(by: { $0.revision < $1.revision }) {
            return (latest, damaged ? .recovered : .clean)
        }
        return (blank, damaged ? .damaged : .clean)
    }

    // Alternate complete snapshots. A failed write cannot corrupt the last good snapshot.
    func save(_ game: SavedGame) throws {
        guard game.valid else { throw CocoaError(.fileWriteUnknown) }
        try disk.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(game)
        guard data.count <= BakeryBackup.byteLimit else {throw BakeryBackup.Failure.tooLarge}
        try data.write(to: url(game.revision % 2), options: .atomic)
    }
}
