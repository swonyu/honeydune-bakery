import Foundation

enum Icing: Int, CaseIterable, Codable, Identifiable {
    case vanilla, berry, cocoa, mint, blueberry
    var id: Int { rawValue }

    var name: Words {
        switch self {
        case .vanilla: Words("Vanilla", "فانيلا")
        case .berry: Words("Strawberry", "فراولة")
        case .cocoa: Words("Cocoa", "كاكاو")
        case .mint: Words("Mint", "نعناع")
        case .blueberry: Words("Blueberry", "توت")
        }
    }
}

// One integer per point keeps a hand drawing portable between screen sizes.
struct Crumb: Equatable, Codable {
    fileprivate let packed: UInt32
    var x: Double { Double(packed % 1024) / 1000 }
    var y: Double { Double(packed / 1024) / 1000 }
    var onCookie: Bool { squaredDistance(to: .center) <= 0.389 * 0.389 }
    static let center = Crumb(0.5, 0.5)

    init(_ x: Double, _ y: Double) {
        let a = x.isFinite ? max(0, min(1, x)) : 0.5
        let b = y.isFinite ? max(0, min(1, y)) : 0.5
        packed = UInt32((a * 1000).rounded()) + 1024 * UInt32((b * 1000).rounded())
    }

    fileprivate init(packed: UInt32) {
        self.packed = packed
    }

    init(from decoder: Decoder) throws {
        packed = try decoder.singleValueContainer().decode(UInt32.self)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(packed)
    }

    func squaredDistance(to other: Crumb) -> Double {
        let dx = x - other.x, dy = y - other.y
        return dx * dx + dy * dy
    }

    func projectedOntoCookie() -> Crumb {
        let dx = x - 0.5, dy = y - 0.5
        let radius = hypot(dx, dy)
        guard radius > 0.385 else { return self }
        return Crumb(0.5 + 0.385 * dx / radius, 0.5 + 0.385 * dy / radius)
    }

    func distanceToSegment(_ a: Crumb, _ b: Crumb) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y
        let length = dx * dx + dy * dy
        if length == 0 { return squaredDistance(to: a) }
        let t = max(0, min(1, ((x - a.x) * dx + (y - a.y) * dy) / length))
        let rx = x - a.x - t * dx, ry = y - a.y - t * dy
        return rx * rx + ry * ry
    }
}

struct Ribbon: Codable, Equatable {
    var color: Icing
    var points: [Crumb]

    private enum CodingKeys: String, CodingKey {
        case color, points, pointBytes
    }

    init(color: Icing, points: [Crumb]) {
        self.color = color
        self.points = points
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        color = try container.decode(Icing.self, forKey: .color)
        guard container.contains(.pointBytes) else {
            let legacy = try container.decode([UInt32].self, forKey: .points)
            guard (1...Cookie.maxPoints).contains(legacy.count) else {
                throw DecodingError.dataCorruptedError(forKey: .points, in: container,
                                                       debugDescription: "Invalid icing length")
            }
            points = legacy.map(Crumb.init(packed:))
            return
        }
        let encoded = try container.decode(String.self, forKey: .pointBytes)
        let pointWidth = MemoryLayout<UInt32>.size
        let maxByteCount = Cookie.maxPoints * pointWidth
        guard !container.contains(.points), !encoded.isEmpty,
              encoded.utf8.count <= (maxByteCount + 2) / 3 * 4,
              let data = Data(base64Encoded: encoded),
              data.count <= maxByteCount,
              data.count.isMultiple(of: pointWidth) else {
            throw DecodingError.dataCorruptedError(forKey: .pointBytes, in: container,
                                                   debugDescription: "Invalid ribbon point bytes")
        }
        points = data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            stride(from: 0, to: bytes.count, by: pointWidth).map { offset in
                let word = bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
                return Crumb(packed: UInt32(littleEndian: word))
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(color, forKey: .color)
        // Persist each packed point as a little-endian UInt32.
        let words = points.map { $0.packed.littleEndian }
        let encoded = words.withUnsafeBytes { Data($0).base64EncodedString() }
        try container.encode(encoded, forKey: .pointBytes)
    }

    func touches(_ dot: Crumb) -> Bool {
        let tolerance = 0.053 * 0.053
        guard let start = points.first else { return false }
        if start.squaredDistance(to: dot) <= tolerance { return true }
        for i in points.indices.dropFirst() where dot.distanceToSegment(points[i - 1], points[i]) <= tolerance {
            return true
        }
        return false
    }
}

struct Cookie: Codable, Equatable {
    // These limits include both hand-piped shapes and stamped outlines.
    static let maxRibbons = 64
    static let maxPoints = 2200
    var ribbons = [Ribbon]()
    var pointCount: Int { ribbons.reduce(0) { $0 + $1.points.count } }
    var isFull: Bool { ribbons.count >= Self.maxRibbons || pointCount >= Self.maxPoints }
    var isBlank: Bool { ribbons.isEmpty }
    var isValid: Bool {
        ribbons.count <= Self.maxRibbons && pointCount <= Self.maxPoints &&
        ribbons.allSatisfy { !$0.points.isEmpty && $0.points.allSatisfy(\.onCookie) }
    }

    func marks(_ pattern: CookiePattern) -> [Bool] {
        pattern.dots.map { dot in ribbons.contains(where: { $0.touches(dot) }) }
    }

    func matches(_ pattern: CookiePattern) -> Bool {
        let progress = marks(pattern)
        return !progress.isEmpty && progress.filter { $0 }.count * 10 >= progress.count * 7
    }

    @discardableResult
    mutating func stamp(_ pattern: CookiePattern, in color: Icing) -> Bool {
        let stamped = pattern.lines.map { Ribbon(color: color, points: $0) }
        guard ribbons.count + stamped.count <= Self.maxRibbons,
              pointCount + stamped.reduce(0, { $0 + $1.points.count }) <= Self.maxPoints else { return false }
        ribbons += stamped
        return true
    }
}

// A keepsake belongs to the bakery sign (slot 0) or to one regular (slots 1–9).
struct CookieBook: Codable, Equatable {
    private(set) var finished: [Int: Cookie] = [:]
    private(set) var drafts: [Int: Cookie] = [:]
    static func slot(_ guest: Regular?) -> Int { guest.map { $0.id + 1 } ?? 0 }

    func cookie(for guest: Regular?) -> Cookie? { finished[Self.slot(guest)] }
    func draft(for guest: Regular?) -> Cookie? { drafts[Self.slot(guest)] }
    var gifts: Int { finished.keys.filter { $0 > 0 }.count }
    var signature: Cookie? { finished[0] }

    fileprivate mutating func keep(_ cookie: Cookie, for guest: Regular?, final: Bool) {
        let key = Self.slot(guest)
        if final {
            finished[key] = cookie
            drafts[key] = nil
        } else {
            drafts[key] = cookie
        }
    }

    func valid(for letters: Set<Regular>) -> Bool {
        let unlocked = Set(letters.map { Self.slot($0) } + [0])
        return finished.allSatisfy { unlocked.contains($0.key) && !$0.value.isBlank && $0.value.isValid } &&
            drafts.allSatisfy { unlocked.contains($0.key) && $0.value.isValid }
    }
}

extension Bakery {
    var album: CookieBook { cookies ?? CookieBook() }
    var openRequests: [Regular] {
        Regular.allCases.filter { letters.contains($0) && album.cookie(for: $0) == nil }
    }

    @discardableResult
    mutating func keepDraft(_ cookie: Cookie, for guest: Regular?) -> Bool {
        if let guest, !letters.contains(guest) { return false }
        guard cookie.isValid else { return false }
        if cookies == nil { cookies = CookieBook() }
        cookies?.keep(cookie, for: guest, final: false)
        return true
    }

    // A revised gift never pays twice. Players can redecorate the shop sign at any time.
    mutating func deliver(_ cookie: Cookie, for guest: Regular?) -> Int? {
        guard !awaitingChoice, !cookie.isBlank, cookie.isValid else { return nil }
        if let guest {
            guard letters.contains(guest), cookie.matches(guest.pattern) else { return nil }
        }
        let reward = album.cookie(for: guest) == nil ? guest?.commission ?? 0 : 0
        if cookies == nil { cookies = CookieBook() }
        cookies?.keep(cookie, for: guest, final: true)
        if reward > 0 { earn(reward) }
        return reward
    }
}

