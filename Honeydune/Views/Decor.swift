import SwiftUI

struct Tablecloth: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 24
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.vanilla))
            for x in stride(from: 0, to: size.width, by: step) {
                let rect = CGRect(x: x, y: 0, width: step / 2, height: size.height)
                context.fill(Path(rect), with: .color(.cherry.opacity(0.25)))
            }
            for y in stride(from: 0, to: size.height, by: step) {
                let rect = CGRect(x: 0, y: y, width: size.width, height: step / 2)
                context.fill(Path(rect), with: .color(.cherry.opacity(0.25)))
            }
        }
        .clipShape(.rect(cornerRadius: 16))
        .padding(.horizontal, 6)
        .allowsHitTesting(false)
    }
}

struct Lights: View {
    let height: CGFloat
    var body: some View {
        Canvas { context, size in
            var cable = Path()
            cable.move(to: .init(x: 0, y: height - 40))
            cable.addQuadCurve(to: .init(x: size.width, y: height - 40), control: .init(x: size.width / 2, y: height + 34))
            context.stroke(cable, with: .color(.cocoa), lineWidth: 1.5)
            for i in 0..<13 {
                let t = (CGFloat(i) + 0.5) / 13
                let point = CGPoint(x: size.width * t, y: height - 34 + 148 * (1 - t) * t)
                let frame = CGRect(x: point.x-4, y: point.y-6, width: 8, height: 12)
                context.fill(Path(ellipseIn: frame.insetBy(dx: -5, dy: -5)), with: .color(Color.honey.opacity(0.34)))
                context.fill(Path(ellipseIn: frame), with: .color(.vanilla))
                context.stroke(Path(ellipseIn: frame), with: .color(.caramel), lineWidth: 1.2)
            }
        }.allowsHitTesting(false)
    }
}

struct Flowers: View {
    var body: some View {
        HStack {
            Painting("garland", 83).rotationEffect(.degrees(-25)).offset(x:-29)
            Spacer()
            Painting("garland", 83).rotationEffect(.degrees(25)).offset(x:29)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 108)
        .allowsHitTesting(false)
    }
}
