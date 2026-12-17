import SwiftUI

/// The product stays recognizable on its little menu sign. What remains
/// on the ceramic tells the player the last portion was just served.
struct EmptyDish: View {
    let food: Treat
    let height: CGFloat
    let active: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            label
                .offset(y: -height * 0.262)
            Painting("plate")
                .frame(height: height * 0.317)
                .shadow(color: Color.cocoa.opacity(0.24), radius: 2, y: 3)
                .overlay {
                    Remnants(food: food)
                        .frame(width: height * 0.5, height: height * 0.152)
                        .offset(y: -height * 0.014)
                }
        }
        .frame(height: height * 0.602, alignment: .bottom)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var label: some View {
        ZStack {
            RoundedRectangle(cornerRadius: height * 0.065)
                .fill(Color.crust)
                .offset(y: 1.2)
            RoundedRectangle(cornerRadius: height * 0.065)
                .fill(active ? Color.butter : .vanilla)
                .overlay {
                    RoundedRectangle(cornerRadius: height * 0.065)
                        .strokeBorder(Color.crust, lineWidth: 1.4)
                }
            Painting(food.art, height * 0.287)
                .offset(y: -height * 0.018)
        }
        .frame(width: height * 0.425, height: height * 0.359)
        .rotationEffect(.degrees(-5))
    }
}

private struct Remnants: View {
    let food: Treat
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            if food.drink {
                let syrup = switch food {
                case .milk: Color(red: 0.95, green: 0.31, blue: 0.44)
                case .lemonade: Color(red: 0.91, green: 0.63, blue: 0.11)
                default: Color(red: 0.67, green: 0.31, blue: 0.08)
                }
                for (x, y, r) in [(0.43, 0.44, 0.36), (0.61, 0.62, 0.195), (0.76, 0.37, 0.10)] {
                    let box = CGRect(x: w * x - h * r, y: h * (y - r * 0.53), width: h * r * 2, height: h * r * 1.06)
                    let drop = Path(ellipseIn: box)
                    context.fill(drop, with: .color(syrup))
                    context.stroke(drop, with: .color(Color.crust.opacity(0.72)), lineWidth: 0.65)
                    let light = Path(ellipseIn: CGRect(x: box.midX - box.width * 0.28,
                                                       y: box.midY - box.height * 0.28,
                                                       width: box.width * 0.3, height: box.height * 0.26))
                    context.fill(light, with: .color(.white.opacity(0.93)))
                }
            } else {
                let fill = switch food {
                case .roll: Color(red: 0.49, green: 0.63, blue: 0.14)
                case .macaron: Color(red: 0.92, green: 0.38, blue: 0.52)
                case .fudge: Color.crust
                default: Color(red: 0.94, green: 0.56, blue: 0.15)
                }
                for (x, y, r) in [(0.21,0.39,0.085), (0.35,0.43,0.163), (0.41,0.69,0.10), (0.60,0.43,0.088), (0.74,0.57,0.134)] {
                    let a = w * x, b = h * y, d = r * h
                    var crumb = Path()
                    crumb.move(to: .init(x: a - d, y: b))
                    crumb.addLine(to: .init(x: a + d * 0.28, y: b - d * 0.91))
                    crumb.addLine(to: .init(x: a + d, y: b + d * 0.44))
                    crumb.addLine(to: .init(x: a - d * 0.5, y: b + d * 0.69))
                    crumb.closeSubpath()
                    context.fill(crumb, with: .color(fill))
                    context.stroke(crumb, with: .color(.crust), style: .init(lineWidth: 0.78, lineJoin: .round))
                }
            }
        }
    }
}
