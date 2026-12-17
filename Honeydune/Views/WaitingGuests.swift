import SwiftUI

/// One regular at a time occupies themselves. A pose belongs to a specific
/// order, so its successor can't inherit the last customer's prop.
struct WaitingGuests: View {
    let desk: Counter
    let delivery: HandDelivery
    let height: CGFloat
    let short: Bool

    @State private var performing: Order.ID?
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.quietGame) private var quiet
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let active = !quiet && phase == .active && !lowPower && desk.page == nil &&
            !desk.game.awaitingChoice && desk.diskStatus == .clean
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(0..<3, id: \.self) { lane in
                GuestView(desk: desk, lane: lane, height: height, compact: short,
                          gestures: active, occupied: performing == desk.game.orders[lane].id,
                          offering: delivery.carriedFood)
                    .anchorPreference(key: CounterFrames.self, value: .bounds) { [.lane(lane): $0] }
                    .onGeometryChange(for: CGRect.self) { element in
                        element.frame(in: .named(HandDelivery.space))
                    } action: { rect in
                        delivery.guests[lane] = rect
                    }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .task(id: active) {
            performing = nil
            guard active else { return }
            var lane = (desk.game.served + 1) % 3
            do {
                try await Task.sleep(for: .milliseconds(3800))
                while !Task.isCancelled {
                    if delivery.hold == nil, desk.sales.isEmpty {
                        let guest = desk.game.orders[lane]
                        performing = guest.id
                        try await Task.sleep(for: .milliseconds(guest.guest == .bear ? 2150 : 1850))
                        performing = nil
                    }
                    lane = (lane + 1) % 3
                    try await Task.sleep(for: .seconds(Double.random(in: 4.1...6.7)))
                }
            } catch { return }
        }
    }
}

/// The prop is part of a separate illustrated cel. Only tiny highlights,
/// petals and puffs move between frames. Their positions are relative to
/// the painted area, independent of the counter's language and dimensions.
struct GuestPastime: View {
    let guest: Regular
    @State private var began = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
            let time = tick.date.timeIntervalSince(began)
            Canvas { context, size in
                var brush = GuestInk(context: context, size: size, time: time)
                brush.accents(for: guest)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct GuestInk {
    var context: GraphicsContext
    let size: CGSize
    let time: TimeInterval

    private func point(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: x * size.width, y: y * size.height)
    }

    mutating func accents(for guest: Regular) {
        switch guest {
        case .fox:
            // Two rings of Safi's bell.
            ripple(at: point(0.35, 0.62), angle: .pi + 0.2, delay: 0.08)
            ripple(at: point(0.35, 0.62), angle: .pi + 0.2, delay: 0.62)
        case .tabby:
            flash(at: point(0.478, 0.68), delay: 0.42)
            flash(at: point(0.626, 0.745), delay: 0.73, radius: 4.6)
        case .rabbit:
            petal(from: point(0.71, 0.554), delay: 0.12, shade: .pink)
        case .bear:
            puff(from: point(0.639, 0.385), delay: 0.15, extent: 12)
            puff(from: point(0.659, 0.398), delay: 0.66, extent: 7)
        case .kitten:
            bead(from: point(0.766, 0.434))
        case .camel:
            petal(from: point(0.866, 0.447), delay: 0.24, shade: .mintLeaf)
        case .hedgehog:
            flash(at: point(0.346, 0.37), delay: 0.26, radius: 8.2)
            flash(at: point(0.727, 0.322), delay: 0.57)
        case .duck:
            // Nunu rocks a folded boat in imaginary waves.
            wave(at: point(0.461, 0.693), delay: 0.08)
            wave(at: point(0.546, 0.748), delay: 0.59)
        case .pup:
            flash(at: point(0.342, 0.402), delay: 0.2, radius: 6.6)
            flash(at: point(0.714, 0.395), delay: 0.94, radius: 6.6)
        }
    }

    private func interval(_ delay: Double, _ length: Double) -> Double? {
        let t = (time - delay) / length
        return t > 0 && t < 1 ? t : nil
    }

    private func traced(_ path: Path, opacity: Double, weight: Double, color: Color = .white) {
        var paint = context
        paint.opacity = opacity
        paint.stroke(path, with: .color(.cocoa.opacity(0.72)),
                     style: .init(lineWidth: weight + 1.45, lineCap: .round, lineJoin: .round))
        paint.stroke(path, with: .color(color),
                     style: .init(lineWidth: weight, lineCap: .round, lineJoin: .round))
    }

    private func flash(at c: CGPoint, delay: Double, radius: Double = 7.7) {
        guard let t = interval(delay, 0.51) else { return }
        var path = Path()
        let r = radius * sin(t * .pi)
        for i in 0..<8 {
            let theta = Double(i) * .pi / 4 - 0.24 + t * 0.51
            let d = i.isMultiple(of: 2) ? r : r * 0.26
            let p = CGPoint(x: c.x + cos(theta) * d, y: c.y + sin(theta) * d)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        var paint = context
        paint.opacity = min(1, sin(t * .pi) * 2)
        paint.stroke(path, with: .color(.caramel), style: .init(lineWidth: 2, lineJoin: .round))
        paint.fill(path, with: .color(.white))
    }

    private func ripple(at p: CGPoint, angle: Double, delay: Double) {
        for i in 0...1 {
            guard let t = interval(delay + 0.11 * Double(i), 0.5) else { continue }
            let r = 12 + 18 * t
            var path = Path()
            path.addArc(center: p, radius: r, startAngle: .radians(angle - 0.42),
                        endAngle: .radians(angle + 0.42), clockwise: false)
            traced(path, opacity: sin(t * .pi), weight: 1.65, color: .honey)
        }
    }

    private func petal(from origin: CGPoint, delay: Double, shade: Color) {
        guard let t = interval(delay, 1.44) else { return }
        var paint = context
        let x = 12 * sin(t * .pi * 2.15) + 8 * t
        paint.translateBy(x: origin.x + x, y: origin.y + 40 * t - 8 * sin(.pi * t))
        paint.rotate(by: .radians(1.24 + 2.6 * sin(.pi * t * 1.5)))
        paint.opacity = min(1, 3 * sin(t * .pi))
        let path = Path(ellipseIn: CGRect(x: -3, y: -4.8, width: 6, height: 9.6))
        paint.stroke(path, with: .color(.vanilla), lineWidth: 2.0)
        paint.fill(path, with: .color(shade))
    }

    private func puff(from origin: CGPoint, delay: Double, extent: Double) {
        guard let t = interval(delay, 1.29) else { return }
        let r = (0.23 + 0.77 * t) * extent
        let x = origin.x + 4 + 26 * sin(.pi * t / 2)
        let y = origin.y - 3 - 21 * t * t
        var paint = context
        paint.opacity = sin(.pi * t) * 0.82
        for (dx, dy, a) in [(0.0, -0.26, 0.84), (0.75, 0.24, 0.69), (-0.7, 0.24, 0.65)] {
            let dot = Path(ellipseIn: CGRect(x: x + (dx - a) * r, y: y + (dy - a) * r,
                                             width: 2 * r * a, height: 2 * r * a))
            paint.fill(dot, with: .color(.vanilla))
        }
    }

    private func bead(from origin: CGPoint) {
        guard let t = interval(0.22, 0.94) else { return }
        let fall = max((t - 0.58) / 0.42, 0)
        let r = min(3.2, 0.48 + 6.2 * t)
        let p = CGPoint(x: origin.x + 4 * t, y: origin.y + 4 * t + 59 * fall * fall)
        var paint = context
        paint.opacity = min(1, 5 * sin(t * .pi))
        let dot = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2.4 * r))
        paint.stroke(dot, with: .color(.vanilla), lineWidth: 1.7)
        paint.fill(dot, with: .color(.indigo))
    }

    private func wave(at p: CGPoint, delay: Double) {
        guard let t = interval(delay, 1.03) else { return }
        let x = p.x - 27 + t * 13, y = p.y - 2 * sin(.pi * t * 2)
        var water = Path()
        water.move(to: .init(x: x, y: y))
        for k in 0..<3 {
            let a = x + 13 * Double(k)
            water.addQuadCurve(to: .init(x: a + 13, y: y), control: .init(x: a + 6.5, y: y + 6.3))
        }
        traced(water, opacity: sin(t * .pi), weight: 1.9, color: .cyan)
    }
}
