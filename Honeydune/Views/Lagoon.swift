import SwiftUI

private extension CGPoint {
    func at(_ scale: CGFloat) -> CGPoint {
        CGPoint(x: x * scale, y: y * scale)
    }
}

/// The printed board and the moving boat use exactly the same chart coordinates.
struct Lagoon: View {
    let trace: ChartTrace
    let boat: Vessel
    var necklace = false
    var time: Double?
    private var puzzle: LagoonPuzzle { trace.puzzle }
    private var wake: Wake { Wake(path: trace.path, side: puzzle.n) }

    private var landmarks: Set<Int> {
        var points = puzzle.reefs.union([puzzle.finish, puzzle.pearl])
        for stop in puzzle.pairs {
            points.insert(stop.pickup)
            points.insert(stop.guest)
        }
        return points
    }

    private func reef(_ cell: Int) -> String {
        let order = puzzle.reefs.sorted().firstIndex(of: cell) ?? 0
        let palette: [String] = switch trace.trip.vessel {
        case .lemon: ["reef", "reef2", "reef1", "reef3"]
        case .dhow: ["reef4", "reef5", "reef6", "reef1"]
        case .bakery: ["reef7", "reef8", "reef9"]
        }
        return palette[(order + trace.trip.id) % palette.count]
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size.width / CGFloat(puzzle.n)
            let d = time.map { wake.travel($0) } ?? wake.distance
            let line = Array(trace.path.prefix(Int(d + 0.16) + 1))
            ZStack {
                LagoonLight(period: trace.trip.vessel)
                GridWaves(wake: wake, marks: landmarks, options: time == nil ? trace.options : [], distance: d, sailing: time != nil)
                ForEach(puzzle.reefs.sorted(), id: \.self) { cell in
                    Painting(reef(cell), size * 0.88)
                        .shadow(color: .black.opacity(0.23), radius: 0.5, y: 2)
                        .position(wake.point(cell).at(size))
                }
                if d < wake.distance || !trace.done {
                    Painting("jetty", size * 0.89)
                        .shadow(color: .black.opacity(0.22), radius: 1, y: 2)
                        .position(wake.point(puzzle.finish).at(size))
                }
                if !line.contains(puzzle.pearl) {
                    Painting("pearl", size * 0.75)
                        .shadow(color: Color.vanilla.opacity(0.9), radius: 4)
                        .position(wake.point(puzzle.pearl).at(size))
                } else if line.last != puzzle.pearl {
                    Painting("pearl", size * 0.43).position(wake.point(puzzle.pearl).at(size))
                }
                ForEach(trace.trip.deliveries, id: \.pickup) { stop in
                    if !line.contains(stop.pickup) {
                        ParcelBubble(food: stop.food, diameter: size * 0.77)
                            .position(wake.point(stop.pickup).at(size))
                    } else if line.last != stop.pickup {
                        collected(size).position(wake.point(stop.pickup).at(size))
                    }
                    if !line.contains(stop.guest) {
                        WaitingJetty(stop: stop, side: size, carrying: line.contains(stop.pickup))
                            .position(wake.point(stop.guest).at(size))
                    } else if line.last != stop.guest {
                        ZStack {
                            Painting(stop.customer.happy, size * 0.68)
                            collected(size).offset(x: size * 0.21, y: size * 0.14)
                        }.position(wake.point(stop.guest).at(size))
                    }
                }
                movingBoat(side: size, distance: d)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.crust, lineWidth: 3.25)
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .inset(by: 2.65)
                .strokeBorder(Color.butter, lineWidth: 2.25)
        }
        .shadow(color: .cocoa.opacity(0.16), radius: 1.5, y: 3)
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func collected(_ size: CGFloat) -> some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.16, weight: .black))
            .frame(width: size * 0.3, height: size * 0.3)
            .background(Color.mintLeaf, in: Circle())
            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            .foregroundStyle(.white)
    }

    private func movingBoat(side: CGFloat, distance: Double) -> some View {
        let location = wake.position(at: distance)
        let previous = wake.position(at: distance - 0.07)
        let next = wake.position(at: distance + 0.07)
        let bend = time == nil ? 0 : (next.y - previous.y) * 23
        let size = side * 0.875
        return ZStack {
            Ellipse().fill(Color.black.opacity(0.28))
                .frame(width: size * 0.84, height: size * 0.16)
                .offset(y: size * 0.402)
            Painting(boat.art, size)
                .shadow(color: Color.vanilla.opacity(0.75), radius: 2)
                .overlay {
                    if necklace {
                        PearlString().frame(width: size * 0.69, height: size * 0.152)
                            .offset(x: -0.054 * size, y: 0.243 * size)
                    }
                }
                .rotationEffect(.degrees(bend))
        }
        .position(location.at(side))
    }
}

private struct ParcelBubble: View {
    let food: Treat
    let diameter: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(Color.vanilla)
                .overlay(Circle().strokeBorder(Color.crust, lineWidth: diameter > 32 ? 1.9 : 1.25))
            Painting(food.art, diameter * 0.845)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: .cocoa.opacity(0.25), radius: 1, y: 2)
    }
}

private struct WaitingJetty: View {
    let stop: Voyage.Delivery
    let side: CGFloat
    let carrying: Bool
    var body: some View {
        ZStack {
            if carrying {
                Circle().fill(Color.honey.opacity(0.74))
                    .overlay(Circle().strokeBorder(Color.vanilla, lineWidth: 2))
                    .frame(width: side * 0.87, height: side * 0.87)
            }
            Ellipse().fill(Color.crust).frame(width: side * 0.77, height: side * 0.23)
                .offset(y: side * 0.28)
            Ellipse().fill(Color.butter).frame(width: side * 0.72, height: side * 0.16)
                .offset(y: side * 0.258)
            Painting(stop.customer.art, side * 0.775)
                .offset(x: -side * 0.06, y: -side * 0.066)
            ParcelBubble(food: stop.food, diameter: side * 0.426)
                .offset(x: side * 0.24, y: side * 0.196)
        }
    }
}

private struct LagoonLight: View {
    let period: Vessel
    var body: some View {
        ZStack {
            Image(decorative: "lagoon").resizable().scaledToFill()
            if period == .dhow {
                LinearGradient(colors: [
                    Color(red: 0.79, green: 0.325, blue: 0.24).opacity(0.81),
                    Color(red: 0.50, green: 0.278, blue: 0.48).opacity(0.6),
                    Color(red: 0.11, green: 0.22, blue: 0.53).opacity(0.68)
                ], startPoint: .topLeading, endPoint: .bottomTrailing)
                reflection(at: 0.25, tint: .butter)
            } else if period == .bakery {
                RadialGradient(colors: [
                    Color(red: 0.09, green: 0.24, blue: 0.55).opacity(0.64),
                    Color(red: 0.08, green: 0.125, blue: 0.39).opacity(0.88)
                ], center: UnitPoint(x: 0.67, y: 0.17), startRadius: 0, endRadius: 280)
                reflection(at: 0.72, tint: Color(red: 0.65, green: 0.94, blue: 1))
            }
        }
    }

    private func reflection(at x: CGFloat, tint: Color) -> some View {
        Canvas { context, size in
            let w = size.width
            for i in 0..<62 {
                let angle = CGFloat(i) * 2.421
                let k = CGFloat(i) / 62
                let p = CGPoint(x: w * (x + (0.055 + k * 0.18) * sin(angle)),
                                y: w * k * 0.59)
                let length = w * 0.048 * (1.2 - k) * (1 + cos(7 * angle) * 0.68)
                var path = Path()
                path.move(to: CGPoint(x: p.x - length, y: p.y + 1))
                path.addQuadCurve(to: CGPoint(x: p.x + length, y: p.y - 1),
                                  control: CGPoint(x: p.x, y: p.y + cos(angle) * 3.6))
                context.stroke(path, with: .color(tint.opacity(0.42 * (1 - k))),
                               style: .init(lineWidth: 2.05 - k, lineCap: .round))
            }
        }
    }
}

private struct GridWaves: View {
    let wake: Wake
    let marks: Set<Int>
    let options: [Int]
    let distance: Double
    let sailing: Bool
    private let deep = Color(red: 0, green: 0.27, blue: 0.34)

    var body: some View {
        Canvas { context, canvas in
            let n = wake.side, w = canvas.width, unit = w / CGFloat(n)
            var grid = Path()
            for i in 1..<n {
                let c = CGFloat(i) * unit
                grid.move(to: CGPoint(x: 0, y: c))
                grid.addLine(to: CGPoint(x: w, y: c))
                grid.move(to: CGPoint(x: c, y: 0))
                grid.addLine(to: CGPoint(x: c, y: w))
            }
            context.stroke(grid, with: .color(deep.opacity(0.46)), lineWidth: 1.4)
            context.stroke(grid, with: .color(.white.opacity(0.51)), style: .init(lineWidth: 1.3, dash: [3, 4]))
            for i in 0..<(n * n) where !wake.path.contains(i) {
                let center = wake.point(i).at(unit)
                if options.contains(i) {
                    let target = Path(ellipseIn: CGRect(x: center.x - unit * 0.403, y: center.y - unit * 0.403, width: unit * 0.806, height: unit * 0.806))
                    context.fill(target, with: .color(.white.opacity(0.12)))
                    context.stroke(target, with: .color(.white.opacity(0.88)), style: .init(lineWidth: 1.85, lineCap: .round, dash: [5, 6]))
                }
                guard !marks.contains(i) else { continue }
                let radius = options.contains(i) ? 4.7 : 2.5
                let marker = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                context.stroke(marker, with: .color(deep.opacity(0.69)), lineWidth: 2.1)
                context.fill(marker, with: .color(.white.opacity(0.94)))
            }
            drawRoute(&context, unit: unit)
        }
    }

    private func drawRoute(_ context: inout GraphicsContext, unit: CGFloat) {
        guard wake.distance > 0 else { return }
        let positions = wake.path.map { wake.point($0).at(unit) }
        var plan = Path()
        plan.addLines(positions)
        if sailing {
            context.stroke(plan, with: .color(Color.vanilla.opacity(0.8)),
                           style: .init(lineWidth: 3.8, lineCap: .round, lineJoin: .round, dash: [2, 8]))
        }
        let thickness = unit * 0.101
        var trail = Path()
        trail.move(to: positions[0])
        for tick in 0...Int(distance * 9) {
            trail.addLine(to: wake.position(at: Double(tick) / 9).at(unit))
        }
        trail.addLine(to: wake.position(at: distance).at(unit))
        func ink(_ color: Color, _ width: CGFloat) {
            context.stroke(trail, with: .color(color), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        ink(deep.opacity(0.79), thickness + 4)
        ink(.vanilla, thickness + 1.2)
        ink(.honey, max(2.5, thickness - 2.5))
        let r = max(5.5, unit * 0.098)
        let knot = Path(ellipseIn: CGRect(x: positions[0].x - r, y: positions[0].y - r, width: r * 2, height: r * 2))
        context.stroke(knot, with: .color(deep), lineWidth: 4.3)
        context.fill(knot, with: .color(.vanilla))
        context.stroke(knot, with: .color(.honey), lineWidth: 2.5)
        if sailing {
            for bead in 0..<10 {
                let t = Double(bead + 1) / 11
                let d = distance - (0.2 + t * 0.6)
                if d < 0 { continue }
                let position = wake.position(at: d).at(unit)
                let behind = wake.position(at: d - 0.1).at(unit)
                let angle = atan2(position.y - behind.y, position.x - behind.x)
                let spread = unit * (0.07 + 0.23 * t)
                let rad = (1 - t) * unit * 0.053
                for sign: CGFloat in [-1, 1] {
                    let x = position.x - sign * sin(angle) * spread
                    let y = position.y + sign * cos(angle) * spread
                    let bubble = Path(ellipseIn: CGRect(x: x - rad, y: y - rad, width: 2 * rad, height: 2 * rad))
                    context.fill(bubble, with: .color(.white.opacity(0.98 - 0.4 * t)))
                }
            }
        }
    }
}
