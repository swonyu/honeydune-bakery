import SwiftUI

enum CounterAnchor: Hashable {
    case till
    case lane(Int)
}

struct CounterFrames: PreferenceKey {
    static let defaultValue: [CounterAnchor: Anchor<CGRect>] = [:]
    static func reduce(value: inout [CounterAnchor: Anchor<CGRect>], nextValue: () -> [CounterAnchor: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// Short-lived feedback anchored to the actual ticket and till in either writing direction.
struct TillFlights: View {
    let desk: Counter
    let bounds: CounterFrames.Value
    @Environment(\.quietGame) private var quiet
    var body: some View {
        GeometryReader { scene in
            if !quiet, let target = bounds[.till], desk.page == nil {
                ForEach(0..<3, id: \.self) { index in
                    if let sale = desk.sales[index], let origin = bounds[.lane(index)] {
                        let tile = scene[origin], till = scene[target]
                        CoinFlight(start: CGPoint(x: tile.midX, y: tile.minY + 38),
                                   end: CGPoint(x: desk.l == .ar ? till.maxX - 23 : till.minX + 23, y: till.midY))
                            .id(sale.order.id)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct CoinFlight: View {
    let start: CGPoint
    let end: CGPoint
    @State private var began = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 45)) { time in
            let elapsed = time.date.timeIntervalSince(began)
            Canvas { context, _ in
                let coin = context.resolve(Image(decorative: "coin"))
                for i in 0..<3 {
                    let t = (elapsed - Double(2 - i) * 0.067) / 0.615
                    guard t >= 0 && t <= 1 else { continue }
                    let spread = (Double(i) - 1) * 18
                    let x = start.x + (end.x - start.x) * t + (spread - 10) * 4 * t * (1 - t)
                    let y = start.y + (end.y - start.y) * t - (74 + spread) * 4 * t * (1 - t)
                    let size = 16 + 6 * sin(.pi * t)
                    let rect = CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size)
                    context.opacity = max(0, min(1, min(t * 10, (1 - t) * 12)))
                    context.draw(coin, in: rect)
                }
                if elapsed > 0.53 {
                    let t = min(1.0, (elapsed - 0.53) / 0.31)
                    context.opacity = sin(.pi * t)
                    for i in 0..<7 {
                        let angle = .pi * 2 * Double(i) / 7
                        let r = 10 + 19 * t
                        let location = CGPoint(x: end.x + cos(angle) * r, y: end.y + sin(angle) * r)
                        let box = CGRect(x: location.x - 2.2, y: location.y - 2.2, width: 4.4, height: 4.4)
                        context.fill(Path(ellipseIn: box), with: .color(i % 2 == 0 ? Color.honey : Color.white))
                    }
                }
            }
        }
    }
}

/// Light steam above warm pastries and effervescent bubbles above cold drinks.
/// The timeline exists only for the few seconds that the player is preparing a batch.
struct FreshBatch: View {
    let batch: Batch
    let chilled: Bool
    @Environment(\.quietGame) private var quiet
    @Environment(\.scenePhase) private var phase
    var body: some View {
        if !quiet && phase == .active {
            TimelineView(.animation(minimumInterval: 1.0 / 24)) { time in
                let elapsed = max(0, time.date.timeIntervalSince1970 - batch.start)
                Canvas { context, size in
                    for i in 0..<3 {
                        let u = (elapsed / 1.6 + Double(i) * 0.33).truncatingRemainder(dividingBy: 1)
                        let x = size.width * 0.50 + (Double(i) - 1) * 12.5 + 2 * sin(u * 6.28)
                        let y = size.height - 21 * u
                        context.opacity = sin(.pi * u) * 0.91
                        if chilled {
                            let r = 1.7 + 2.3 * u
                            let bubble = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                            context.fill(bubble, with: .color(.white.opacity(0.44)))
                            context.stroke(bubble, with: .color(.white), lineWidth: 1.4)
                        } else {
                            var wisp = Path()
                            wisp.move(to: .init(x: x, y: y))
                            wisp.addCurve(to: .init(x: x - 1, y: y - 12), control1: .init(x: x + 8, y: y - 4),
                                          control2: .init(x: x - 7, y: y - 8))
                            context.stroke(wisp, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        }
                    }
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

