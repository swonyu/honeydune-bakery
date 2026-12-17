import SwiftUI

/// A small waxed paper sleeve at the counter's edge. The food comes from
/// the ticket. The seal shows the actual cookie the guest bought.
struct PaperBag: View {
    let treats: [Treat]
    let seal: Cookie?
    let paper: Wrapping
    let size: CGFloat

    var body: some View {
        ZStack {
            Sleeve(back: true, style: paper)
            ForEach(Array(treats.enumerated()), id: \.offset) { tag, item in
                let count = treats.count
                let place = Double(tag) - Double(count - 1) / 2
                Painting(item.art, size * (count == 1 ? 0.73 : count == 2 ? 0.58 : 0.51))
                    .rotationEffect(.degrees(place * (count == 2 ? 33 : 23)))
                    .offset(x: size * place * (count == 2 ? 0.35 : 0.25),
                            y: size * (-0.125 + 0.055 * abs(place)))
            }
            Sleeve(back: false, style: paper)
            Group {
                if let sold = seal {
                    CookieArt(cookie: sold).frame(width: size * 0.47, height: size * 0.47)
                } else {
                    Painting("heart", size * 0.35)
                }
            }
            .rotationEffect(.degrees(-6))
            .offset(y: size * 0.229)
        }
        .frame(width: size, height: size)
        .shadow(color: .cocoa.opacity(0.21), radius: 1, y: 1)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct Sleeve: View {
    let back: Bool
    let style: Wrapping

    var body: some View {
        Canvas { context, size in
            // Local coordinate system in hundredths of the bag width.
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            if back {
                var rim = Path()
                rim.move(to: CGPoint(x: 6, y: 47))
                rim.addLine(to: .init(x: 13, y: 28))
                rim.addQuadCurve(to: .init(x: 87, y: 28), control: .init(x: 50, y: 18))
                rim.addLine(to: .init(x: 94, y: 47))
                rim.closeSubpath()
                context.fill(rim, with: .color(.caramel))
                context.stroke(rim, with: .color(.crust), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
            } else {
                var paper = Path()
                paper.move(to: .init(x: 6, y: 44))
                for i in 1...16 {
                    paper.addLine(to: .init(x: 6 + 5.5 * Double(i), y: i.isMultiple(of: 2) ? 44 : 49))
                }
                paper.addLine(to: .init(x: 85, y: 102))
                paper.addLine(to: .init(x: 15, y: 102))
                paper.closeSubpath()
                style.printPaper(paper, in: context)
                context.stroke(paper, with: .color(.crust), style: StrokeStyle(lineWidth: 3.3, lineJoin: .round))
                var fold = Path()
                fold.move(to: .init(x: 15, y: 50))
                fold.addLine(to: .init(x: 23, y: 100))
                fold.move(to: .init(x: 85, y: 50))
                fold.addLine(to: .init(x: 77, y: 100))
                context.stroke(fold, with: .color((style == .stars || style == .tide ? Color.white : .caramel).opacity(0.41)),
                               style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [4,6]))
            }
        }
    }
}

private extension Wrapping {
    var shades: [Color] {
        switch self {
        case .paper: [.butter, Color(red: 0.93, green: 0.59, blue: 0.27)]
        case .peppermint: [Color(red: 0.45, green: 0.93, blue: 0.74), .mintLeaf]
        case .rose: [Color(red: 1, green: 0.78, blue: 0.75), Color(red: 0.87, green: 0.31, blue: 0.38)]
        case .tide: [Color(red: 0.07, green: 0.77, blue: 0.83), Color(red: 0.08, green: 0.28, blue: 0.54)]
        case .stars: [Color(red: 0.34, green: 0.27, blue: 0.59), Color(red: 0.12, green: 0.08, blue: 0.28)]
        }
    }

    func printPaper(_ shape: Path, in context: GraphicsContext) {
        var ink = context
        ink.clip(to: shape)
        ink.fill(shape, with: .linearGradient(.init(colors: shades), startPoint: .init(x: 31, y: 44), endPoint: .init(x: 53, y: 103)))
        switch self {
        case .paper: break
        case .peppermint:
            for i in -1...8 {
                let x = Double(i) * 19
                var line = Path()
                line.move(to: .init(x: x, y: 40))
                line.addLine(to: .init(x: x - 44, y: 104))
                ink.stroke(line, with: .color(.vanilla.opacity(0.81)), lineWidth: 8)
            }
        case .rose:
            for (x, y) in [(22.0,57.0),(19,81),(30,99),(52,48),(68,96),(77,74),(78,53)] {
                for petal in 0..<5 {
                    let angle = Double(petal) * .pi * 0.4
                    let p = CGRect(x: x - 3.5 + 4.4 * cos(angle), y: y - 3.5 + 4.4 * sin(angle), width: 7, height: 7)
                    ink.fill(Path(ellipseIn: p), with: .color(.vanilla))
                }
                let center = CGRect(x: x - 3, y: y - 3, width: 6, height: 6)
                ink.fill(Path(ellipseIn: center), with: .color(.honey))
            }
        case .tide:
            for row in 0...4 {
                let y = Double(row) * 13 + 46
                var waves = Path()
                let start = row.isMultiple(of: 2) ? -12.0 : 0.0
                waves.move(to: .init(x: start, y: y))
                for i in 0...4 {
                    let x = start + 24 * Double(i)
                    waves.addQuadCurve(to: .init(x: x + 24, y: y), control: .init(x: x + 12, y: y + 12))
                }
                ink.stroke(waves, with: .color(.vanilla.opacity(0.87)), lineWidth: 3.4)
            }
        case .stars:
            for (x, y, r) in [(21.0,63.0,10.0), (28,85,6), (44,47,6), (76,82,10), (80,57,8), (63,98,6), (20,96,4), (76,69,3)] {
                var star = Path()
                for ray in 0..<8 {
                    let theta = Double(ray) * .pi / 4
                    let radius = ray.isMultiple(of: 2) ? r : r * 0.34
                    let p = CGPoint(x: x + cos(theta) * radius * 0.83, y: y + sin(theta) * radius)
                    if ray == 0 { star.move(to: p) } else { star.addLine(to: p) }
                }
                star.closeSubpath()
                ink.fill(star, with: .color(r > 6 ? .honey : .vanilla))
            }
            ink.stroke(shape, with: .color(.honey), style: StrokeStyle(lineWidth: 9, lineJoin: .round))
        }
    }
}
