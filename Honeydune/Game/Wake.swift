import CoreGraphics
import Foundation

/// A course in chart units with a short quadratic turn at every corner.
/// The nearest approach stays inside the intended cell, clear of reefs.
struct Wake {
    let path: [Int]
    let side: Int

    var distance: Double { Double(max(0, path.count - 1)) }
    var duration: Double { min(5.4, 1.05 + 0.225 * distance) }

    func point(_ cell: Int) -> CGPoint {
        CGPoint(x: Double(cell % side) + 0.5, y: Double(cell / side) + 0.5)
    }

    func travel(_ seconds: Double) -> Double {
        let t = min(1, max(0, seconds / duration))
        // Constant cruise speed between two short ramps at the docks.
        let ramp = 0.12
        let speed = distance / (1 - ramp)
        if t < ramp { return speed * t * t / (2 * ramp) }
        if t > 1 - ramp { return distance - speed * (1 - t) * (1 - t) / (2 * ramp) }
        return (t - 0.5 * ramp) * speed
    }

    func position(at step: Double) -> CGPoint {
        guard !path.isEmpty else { return .zero }
        let d = max(0, min(distance, step))
        let closest = Int(d.rounded())
        let radius: Double = 0.26
        if closest > 0, closest < path.count - 1, abs(d - Double(closest)) < radius {
            let mid = point(path[closest])
            let a = mix(mid, point(path[closest - 1]), radius)
            let b = mix(mid, point(path[closest + 1]), radius)
            let f = 0.5 + (d - Double(closest)) / (2 * radius)
            return mix(mix(a, mid, f), mix(mid, b, f), f)
        }
        let base = Int(d)
        guard base + 1 < path.count else { return point(path[base]) }
        return mix(point(path[base]), point(path[base + 1]), d - Double(base))
    }

    private func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x * (1 - t) + b.x * t, y: a.y * (1 - t) + b.y * t)
    }
}
