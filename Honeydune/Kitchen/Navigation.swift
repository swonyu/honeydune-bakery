import simd

/// A 7 by 9 kitchen with a circular chef of radius 0.285 in tile units.
struct FloorPlan: Sendable {
    let blocked: UInt64
    private static let radius = 0.285
    private static let lastCell = 62
    private typealias Point = SIMD2<Double>

    init(blocked: UInt64) {
        self.blocked = blocked & (UInt64.max >> 1)
    }

    /// Invalid indices produce a non-finite point that location queries reject.
    static func center(_ index: Int) -> SIMD2<Float> {
        guard (0...lastCell).contains(index) else { return SIMD2(repeating: .nan) }
        return SIMD2(Float(index % 7 - 3), Float(index / 7 - 4))
    }

    static func cell(_ point: SIMD2<Float>) -> Int? {
        let x = Double(point.x) + 3.5
        let y = Double(point.y) + 4.5
        guard x >= 0, x < 7, y >= 0, y < 9 else { return nil }
        return 7 * Int(y) + Int(x)
    }

    func walkable(_ index: Int) -> Bool {
        (0...Self.lastCell).contains(index) && blocked & (UInt64(1) << index) == 0
    }

    func legal(_ point: SIMD2<Float>) -> Bool {
        let position = Point(point)
        let radius = Self.radius
        guard abs(position.x) <= 3.5 - radius, abs(position.y) <= 4.5 - radius else {
            return false
        }
        var tiles = blocked
        while tiles != 0 {
            let index = tiles.trailingZeroBitCount
            tiles &= tiles - 1
            let ox = max(0, abs(position.x - Double(index % 7 - 3)) - 0.5)
            let oy = max(0, abs(position.y - Double(index / 7 - 4)) - 0.5)
            if ox * ox + oy * oy < radius * radius { return false }
        }
        return true
    }

    func visible(_ from: SIMD2<Float>, _ to: SIMD2<Float>) -> Bool {
        guard legal(from), legal(to) else { return false }
        return firstHit(from: Point(from), by: Point(to) - Point(from)) == nil
    }

    func slide(_ point: SIMD2<Float>, by delta: SIMD2<Float>) -> SIMD2<Float> {
        guard legal(point), delta.x.isFinite, delta.y.isFinite else { return point }
        var position = point
        var motion = Point(delta)
        // Beyond two room widths even a straight unobstructed move must have hit a wall.
        let extent = max(abs(motion.x), abs(motion.y))
        if extent > 18 { motion *= 18 / extent }
        for _ in 0..<4 {
            let length = simd_length(motion)
            if length < 0.0000001 { break }
            let start = Point(position)
            guard let hit = firstHit(from: start, by: motion) else {
                let end = SIMD2<Float>(start + motion)
                if legal(end) { return end }
                return roundedSafeEnd(from: position, toward: motion)
            }

            // Leave room for the Float conversion. Preserve the motion parallel to contact.
            let advance = max(0, hit.time - 0.000004 / length)
            let step = motion * advance
            let end = SIMD2<Float>(start + step)
            position = legal(end) ? end : roundedSafeEnd(from: position, toward: step)
            motion *= 1 - hit.time
            motion -= hit.normal * simd_dot(motion, hit.normal)
        }
        return position
    }

    /// Each waypoint is an absolute position. The last point is a requested cell center.
    func route(from: SIMD2<Float>, to targets: [Int], avoiding: SIMD2<Float>? = nil) -> [SIMD2<Float>]? {
        guard legal(from), let start = Self.cell(from) else { return nil }
        var goals: UInt64 = 0
        for index in targets where walkable(index) { goals |= UInt64(1) << index }
        guard goals != 0 else { return nil }

        let otherChef = avoiding.flatMap { $0.x.isFinite && $0.y.isFinite ? Point($0) : nil }
        let count = Self.lastCell + 1
        var cost = Array(repeating: Double.infinity, count: count)
        var parent = Array(repeating: -1, count: count)
        var settled: UInt64 = 0
        cost[start] = 0

        while true {
            // This board has at most 63 nodes. A linear minimum keeps ties deterministic.
            var current = -1
            var lowest = Double.infinity
            for i in 0..<count where settled & (UInt64(1) << i) == 0 && cost[i] < lowest {
                lowest = cost[i]
                current = i
            }
            guard current >= 0 else { return nil }
            if goals & (UInt64(1) << current) != 0 {
                var path = [Self.center(current)]
                while current != start {
                    current = parent[current]
                    path.append(Self.center(current))
                }
                path.reverse()
                return smooth(from: from, path: path, avoiding: otherChef)
            }

            settled |= UInt64(1) << current
            let x = current % 7
            let y = current / 7
            for dy in -1...1 {
                for dx in -1...1 where dx != 0 || dy != 0 {
                    let nx = x + dx
                    let ny = y + dy
                    guard (0..<7).contains(nx), (0..<9).contains(ny) else { continue }
                    let next = ny * 7 + nx
                    guard walkable(next), settled & (UInt64(1) << next) == 0 else { continue }
                    if dx != 0 && dy != 0 && (!walkable(y * 7 + nx) || !walkable(ny * 7 + x)) {
                        continue
                    }
                    let candidate = lowest + Self.travelCost(
                        Point(Self.center(current)), Point(Self.center(next)), avoiding: otherChef
                    )
                    if candidate < cost[next] {
                        cost[next] = candidate
                        parent[next] = current
                    }
                }
            }
        }
    }

    private func smooth(from: SIMD2<Float>, path: [SIMD2<Float>], avoiding other: Point?) -> [SIMD2<Float>] {
        var result: [SIMD2<Float>] = []
        var position = from
        var i = 0
        while i < path.count {
            var j = i
            var baseline = Self.travelCost(Point(position), Point(path[i]), avoiding: other)
            var chosen = i
            while j + 1 < path.count {
                j += 1
                baseline += Self.travelCost(Point(path[j - 1]), Point(path[j]), avoiding: other)
                if visible(position, path[j]),
                   Self.travelCost(Point(position), Point(path[j]), avoiding: other) <= baseline + 0.00001 {
                    chosen = j
                }
            }
            position = path[chosen]
            result.append(position)
            i = chosen + 1
        }
        return result
    }

    /// Integrate a soft proximity penalty over an edge. The other chef never closes a passage.
    private static func travelCost(_ a: Point, _ b: Point, avoiding other: Point?) -> Double {
        let length = simd_distance(a, b)
        guard let other, length > 0 else { return length }
        let samples = max(1, Int((length * 2).rounded(.up)))
        var proximity = 0.0
        for i in 0..<samples {
            let t = (Double(i) + 0.5) / Double(samples)
            proximity += max(0, 1 - simd_distance(a + (b - a) * t, other) / 1.15)
        }
        return length * (1 + 5 * proximity / Double(samples))
    }

    private struct Hit {
        let time: Double
        let normal: Point
    }

    /// Sweep a circle against tile faces and rounded corners analytically.
    private func firstHit(from start: Point, by motion: Point) -> Hit? {
        let speedSquared = simd_length_squared(motion)
        guard speedSquared > 0 else { return nil }
        let end = start + motion
        var hit: Hit?
        func record(_ time: Double, _ normal: Point) {
            if time >= -1e-12, time < (hit?.time ?? 1), simd_dot(motion, normal) < 0 {
                hit = Hit(time: max(0, time), normal: normal)
            }
        }
        let radius = Self.radius
        let wallX = 3.5 - radius
        let wallY = 4.5 - radius
        if end.x < -wallX { record((-wallX - start.x) / motion.x, Point(1, 0)) }
        if end.x > wallX { record((wallX - start.x) / motion.x, Point(-1, 0)) }
        if end.y < -wallY { record((-wallY - start.y) / motion.y, Point(0, 1)) }
        if end.y > wallY { record((wallY - start.y) / motion.y, Point(0, -1)) }

        var tiles = blocked
        while tiles != 0 {
            let index = tiles.trailingZeroBitCount
            tiles &= tiles - 1
            let center = Point(Double(index % 7 - 3), Double(index / 7 - 4))
            let half = 0.5 + radius
            if min(start.x, end.x) > center.x + half || max(start.x, end.x) < center.x - half ||
               min(start.y, end.y) > center.y + half || max(start.y, end.y) < center.y - half {
                continue
            }

            if motion.x != 0 {
                let sign = motion.x > 0 ? -1.0 : 1.0
                let t = (center.x + sign * half - start.x) / motion.x
                if abs(start.y + motion.y * t - center.y) <= 0.5 { record(t, Point(sign, 0)) }
            }
            if motion.y != 0 {
                let sign = motion.y > 0 ? -1.0 : 1.0
                let t = (center.y + sign * half - start.y) / motion.y
                if abs(start.x + motion.x * t - center.x) <= 0.5 { record(t, Point(0, sign)) }
            }
            for sy in [-1.0, 1.0] {
                for sx in [-1.0, 1.0] {
                    let corner = center + Point(0.5 * sx, 0.5 * sy)
                    let offset = start - corner
                    let b = simd_dot(offset, motion)
                    guard b < 0 else { continue }
                    let c = simd_length_squared(offset) - radius * radius
                    let discriminant = b * b - speedSquared * c
                    guard discriminant > 0 else { continue }
                    // Rationalized near root avoids subtracting two similar magnitudes at contact.
                    let t = c / (-b + discriminant.squareRoot())
                    guard t >= -1e-12, t < (hit?.time ?? 1) else { continue }
                    let normal = (offset + motion * t) / radius
                    if sx * normal.x >= 0 && sy * normal.y >= 0 { record(t, normal) }
                }
            }
        }
        return hit
    }

    /// A Double contact point can round a Float just inside a surface.
    private func roundedSafeEnd(from start: SIMD2<Float>, toward step: Point) -> SIMD2<Float> {
        var low = 0.0
        var high = 1.0
        var result = start
        for _ in 0..<24 {
            let middle = (low + high) * 0.5
            let candidate = SIMD2<Float>(Point(start) + middle * step)
            if visible(start, candidate) {
                low = middle
                result = candidate
            } else {
                high = middle
            }
        }
        return result
    }
}
