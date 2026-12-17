import SwiftUI

/// Two hand-positioned ropes at the bow. Each light is one pearl brought back.
struct PearlString: View {
    var count = 15

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width / 32, size.height * 0.17)
            let n = min(15, max(0, count))
            let positions = (0..<15).map { index -> CGPoint in
                let u = Double(index) / 14
                let dip = sin(u * .pi)
                return CGPoint(x: radius + u * (size.width - 2 * radius),
                               y: radius + dip * (size.height - radius * 2.3))
            }
            var cord = Path()
            cord.addLines(positions)
            context.stroke(cord, with: .color(.crust), style: .init(lineWidth: radius * 0.82, lineCap: .round))
            context.stroke(cord, with: .color(.honey), style: .init(lineWidth: radius * 0.43, lineCap: .round))
            for p in positions.prefix(n) {
                let rect = CGRect(x: p.x - radius, y: p.y - radius, width: 2 * radius, height: 2 * radius)
                let pearl = Path(ellipseIn: rect)
                let light = CGPoint(x: p.x - radius * 0.28, y: p.y - radius * 0.37)
                let shell = Gradient(colors: [.white, .vanilla, Color(red: 0.99, green: 0.81, blue: 0.77), Color(red: 0.63, green: 0.45, blue: 0.52)])
                context.fill(pearl, with: .radialGradient(shell, center: light, startRadius: 0, endRadius: radius * 1.42))
                context.stroke(pearl, with: .color(.crust), lineWidth: max(0.5, radius * 0.21))
                context.fill(Path(ellipseIn: CGRect(x: light.x - radius * 0.32, y: light.y - radius * 0.32, width: radius * 0.64, height: radius * 0.64)), with: .color(.white))
            }
        }
        .accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct BoatAtAnchor: View {
    let vessel: Vessel
    let necklace: Bool
    let l: Language
    @Environment(\.quietGame) private var quiet
    @Environment(\.scenePhase) private var phase
    @State private var afloat = false

    var body: some View {
        Image(decorative: "quay").resizable().scaledToFit()
            .overlay {
                GeometryReader { proxy in
                    let w = proxy.size.width
                    let h = proxy.size.height
                    let side = h * 0.687
                    let x = w * 0.472
                    let y = h * 0.843
                    ZStack {
                        Ellipse()
                            .fill(Color(red: 0.013, green: 0.185, blue: 0.243).opacity(0.56))
                            .frame(width: side * 0.89, height: side * 0.114)
                            .blur(radius: 2)
                            .position(x: x - side * 0.032, y: y - side * 0.034)
                        PaintedRipples().frame(width: side * 1.19, height: side * 0.226)
                            .position(x: x, y: y - side * 0.031)
                        Painting(vessel.art, side)
                            .overlay {
                                if necklace {
                                    PearlString()
                                        .frame(width: side * 0.69, height: side * 0.152)
                                        .offset(x: -0.054 * side, y: 0.243 * side)
                                }
                            }
                            .rotationEffect(.degrees(afloat ? 1.3 : 0), anchor: .bottom)
                            .offset(y: afloat ? -3 : 0)
                            .position(x: x, y: y - side * 0.489)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 21))
            .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(Color.crust, lineWidth: 2.5))
            .shadow(color: .cocoa.opacity(0.18), radius: 2, y: 3)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(l("Nunu at sunset aboard \(l(vessel.name))", "نونو على متن \(l(vessel.name)) عند الغروب"))
            .task(id: quiet || phase != .active) {
                afloat = false
                guard !quiet, phase == .active, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
                // A short, finite swell on arrival, then the water is still.
                withAnimation(.easeInOut(duration: 1.36).repeatCount(4, autoreverses: true)) { afloat = true }
            }
    }
}

private struct PaintedRipples: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func curl(_ ox: Double, _ oy: Double, _ width: Double, _ sag: Double, _ thickness: Double) {
                var path = Path()
                path.move(to: .init(x: ox * w, y: oy * h))
                path.addQuadCurve(to: .init(x: (ox + width) * w, y: (oy - 0.08) * h),
                                  control: .init(x: (ox + width * 0.54) * w, y: (oy + sag) * h))
                context.stroke(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.32), .white, Color.vanilla.opacity(0.36)]),
                                                           startPoint: .init(x: ox * w, y: 0), endPoint: .init(x: (ox + width) * w, y: 0)),
                               style: StrokeStyle(lineWidth: thickness, lineCap: .round))
            }
            curl(0.01, 0.46, 0.33, 0.59, 1.55)
            curl(0.62, 0.63, 0.35, 0.15, 1.5)
            curl(0.72, 0.78, 0.17, 0.05, 1.15)
            curl(0.08, 0.8, 0.23, 0.21, 1.0)
            curl(0.29, 0.78, 0.25, 0.14, 1.85)
            curl(0.79, 0.44, 0.12, 0.045, 1.3)
        }
        .accessibilityHidden(true)
    }
}

struct FountainPhoto: View {
    let necklace: Bool
    let l: Language
    var body: some View {
        VStack(spacing: 10) {
            Image(decorative: "starlit-pier")
                .resizable().scaledToFit()
            HStack(spacing: 8) {
                if necklace {
                    PearlString().frame(width: 91, height: 18)
                }
                Text(l("15 voyages", "١٥ رحلة بحرية")).font(.headline.weight(.heavy))
                if necklace { Painting("pearl", 27) }
            }
            .padding(.bottom, 3)
        }
        .padding(9)
        .background(.white)
        .shadow(color: Color.cocoa.opacity(0.2), radius: 3, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l("Safi, Nunu and Fig watch a tiny croissant sail across the fountain in a lemon peel. The bakery boat is moored behind them.",
                               "صافي ونونو وتين يشاهدون كرواسون صغير يبحر في قشرة ليمون على ماء النافورة. ومركب المخبز راسي خلفهم."))
    }
}

struct FountainPage: View {
    let desk: Counter
    var body: some View {
        let l = desk.l
        let port = desk.game.port
        FountainPhoto(necklace: port.necklace, l: l)
        Text(l("All the way across", "وصل للجهة الثانية"))
            .font(.title2.weight(.black)).multilineTextAlignment(.center)
        Text(l("A little fish poked its nose out of the water. Safi broke off the other tip of the croissant. “I saved this for you.”",
               "طلّت سمكة صغيرة من الموية. كسر صافي الطرف الثاني من الكرواسون وقال «خبّيت لك هاللقمة»."))
            .font(.body.weight(.medium)).multilineTextAlignment(.center)
        if port.necklace {
            ItemRow(art: "pearl", title: l("All 15 pearls", "اللآلئ الخمس عشرة"),
                    subtitle: l("Nunu strung your pearls across the bow of the bakery boat.", "علّق نونو عقد اللؤلؤ على مقدّمة مركب المخبز."))
        }
        WarmButton(title: l("Back to the dock", "العودة للمرسى"), art: "skiff2") { desk.open(.harbor) }
            .accessibilityIdentifier("fountain.dock")
        SharePostcard(scene: .fountain(desk.game.bakeryName(l), port.necklace), l: l)
    }
}
