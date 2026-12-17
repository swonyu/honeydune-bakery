import Foundation

/// A local bookmark is an input recording, never a second wallet or a
/// serialized copy of the board. Loading it replays the normal rules.
struct SoloSave: Codable, Equatable, Sendable {
    fileprivate struct Record: Codable, Equatable, Sendable {
        let format: Int
        let level: Int
        let day: Int?
        let tutorial: Bool
        let ticks: Int
        let commands: Data
        let hand: Int
        let ticket: Int?
        let digest: UInt32
        let checksum: UInt32

        var wellFormed: Bool {
            guard format == 1, (1...30).contains(level), (0...1).contains(hand),
                  !tutorial || (level == 1 && day == nil),
                  (0...SoloRecording.maxTicks).contains(ticks),
                  commands.count <= SoloRecording.byteLimit else {return false}
            if let day, !(-10_000_000...10_000_000).contains(day) {return false}
            return Self.check(commands) == checksum
        }

        static func check(_ data: Data) -> UInt32 {
            data.reduce(UInt32(2166136261)) { ($0 ^ UInt32($1)) &* 16777619 }
        }
    }

    private let data: Record?
    var level: Int? {data?.level}
    var day: Int? {data?.day}
    var duration: Int? {data?.ticks}

    fileprivate init(_ record: Record) {
        data = record
    }

    init(from decoder: any Decoder) throws {
        // Broken optional play data must never invalidate the bakery or
        // prevent access to a newer, otherwise valid receipt.
        let decoded = try? Record(from: decoder)
        data = decoded?.wellFormed == true ? decoded : nil
    }

    func encode(to encoder: any Encoder) throws {
        if let data {try data.encode(to: encoder)}
        else {
            var box = encoder.singleValueContainer()
            try box.encodeNil()
        }
    }

    func restore() -> (Shift, SoloRecording)? {
        guard let data, data.wellFormed else {return nil}
        var run = Shift(kitchen: ServiceBook.kitchen(data.level),
                        style: data.day == nil ? .rush : .daily, seed: data.day ?? 0,
                        tutorial: data.tutorial)
        var recorder = SoloRecording(run)
        var stream = CommandStream(data.commands)
        while !stream.finished {
            guard let tick = stream.word(), (run.ticks...data.ticks).contains(tick),
                  let action = stream.next() else {return nil}
            while run.ticks < tick {
                guard !run.ended else {return nil}
                run.step()
            }
            guard !run.ended else {return nil}
            action.perform(on: &run)
        }
        while run.ticks < data.ticks {
            guard !run.ended else {return nil}
            run.step()
        }
        guard !run.ended, run.fingerprint == data.digest, run.chosen == data.hand,
              run.selectedTicket == data.ticket else {return nil}
        // A finger lifted when iOS left the game. Never erase a walking
        // route or deliver sound effects from the replay a second time.
        recorder.continueWith(data.commands)
        recorder.perform(.release, on: &run)
        _ = run.takeEvents()
        return (run, recorder)
    }
}

enum SoloAction: Sendable, Equatable {
    case work(Command)
    case choose(Int)
    case select(Int)
    case release

    func perform(on state: inout Shift) {
        switch self {
        case .work(let command): state.send(command)
        case .choose(let cook): state.choose(cook)
        case .select(let id): state.select(id)
        case .release:
            for i in 0...1 {state.send(.stick(.zero), as: i)}
        }
    }
}

struct SoloRecording: Sendable {
    // A normal kitchen lasts at most a few minutes. These caps also bound
    // work on a damaged file and very long untimed first-bake sessions.
    static let maxTicks = 43_200
    static let byteLimit = 280_000
    private let tutorial: Bool
    private var tape = Data()
    private(set) var full = false

    init(_ start: Shift) {
        tutorial = start.intro
    }

    fileprivate mutating func continueWith(_ commands: Data) {tape = commands}

    mutating func perform(_ action: SoloAction, on run: inout Shift) {
        guard !run.ended else {return}
        if case .release = action, run.chefs.allSatisfy({$0.stick == .zero}) {return}
        if case .work(.stick(.zero)) = action, run.selected.stick == .zero {return}
        if !full {
            let start = tape.count
            if run.ticks > Self.maxTicks || start + 11 > Self.byteLimit {full = true}
            else {
                appendWord(run.ticks)
                switch action {
                case .work(.stick(let v)):
                    guard v.x.isFinite, v.y.isFinite else {tape.removeLast(2);return}
                    // Store the exact axes for solo touch. Multiplayer uses
                    // compact quantized axes on both devices instead.
                    tape.append(7)
                    for axis in [v.x, v.y] {
                        appendWord(Int(axis.bitPattern))
                        appendWord(Int(axis.bitPattern >> 16))
                    }
                case .work(let command):
                    guard let event = CookInput(command) else {tape.removeLast(2);return}
                    tape.append(contentsOf: [event.code, event.a, event.b])
                case .choose(let who):
                    guard run.chefs.indices.contains(who) else {tape.removeLast(2);return}
                    tape.append(contentsOf: [8, UInt8(who)])
                case .select(let id):
                    guard (1...65_535).contains(id), run.queue.contains(where: {$0.id == id}) else {
                        tape.removeLast(2)
                        return
                    }
                    tape.append(9)
                    appendWord(id)
                case .release:
                    tape.append(10)
                }
            }
        }
        action.perform(on: &run)
    }

    private mutating func appendWord(_ value: Int) {
        tape.append(UInt8(truncatingIfNeeded: value))
        tape.append(UInt8(truncatingIfNeeded: value >> 8))
    }

    func save(_ run: Shift) -> SoloSave? {
        guard !full, !run.isTeam, run.timed, !run.ended, run.ticks <= Self.maxTicks,
              run.style == .daily || run.seed == 0 else {return nil}
        let record = SoloSave.Record(format: 1, level: run.kitchen.id,
                                     day: run.style == .daily ? run.seed : nil, tutorial: tutorial,
                                     ticks: run.ticks, commands: tape, hand: run.chosen,
                                     ticket: run.selectedTicket, digest: run.fingerprint,
                                     checksum: SoloSave.Record.check(tape))
        return SoloSave(record)
    }
}

private struct CommandStream {
    let bytes: [UInt8]
    var cursor = 0
    var finished: Bool {cursor == bytes.count}
    init(_ data: Data) {bytes = Array(data)}

    private mutating func byte() -> UInt8? {
        guard cursor < bytes.count else {return nil}
        defer {cursor += 1}
        return bytes[cursor]
    }
    mutating func word() -> Int? {
        guard let lo = byte(), let hi = byte() else {return nil}
        return Int(lo) + 256 * Int(hi)
    }
    private mutating func axis() -> Float? {
        guard let lo = word(), let hi = word() else {return nil}
        let value = Float(bitPattern: UInt32(lo) | (UInt32(hi) << 16))
        return value.isFinite ? value : nil
    }
    mutating func next() -> SoloAction? {
        guard let code = byte() else {return nil}
        switch code {
        case 1...6:
            guard let a = byte(), let b = byte(), let key = CookInput(code, a, b) else {return nil}
            return .work(key.command)
        case 7:
            guard let x = axis(), let y = axis() else {return nil}
            return .work(.stick(TilePoint(x, y)))
        case 8:
            guard let chef = byte(), chef < 2 else {return nil}
            return .choose(Int(chef))
        case 9:
            guard let id = word(), id > 0 else {return nil}
            return .select(id)
        case 10:
            return .release
        default: return nil
        }
    }
}
