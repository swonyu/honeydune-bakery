import SwiftUI

extension Color {
    static let cocoa = Color(red: 0.264, green: 0.128, blue: 0.086)
    static let caramel = Color(red: 0.52, green: 0.266, blue: 0.117)
    static let vanilla = Color(red: 1, green: 0.969, blue: 0.875)
    static let butter = Color(red: 1, green: 0.885, blue: 0.640)
    static let honey = Color(red: 1, green: 0.753, blue: 0.281)
    static let mintLeaf = Color(red: 0.075, green: 0.378, blue: 0.298)
    static let lagoon = Color(red: 0.57, green: 0.895, blue: 0.747)
    static let cherry = Color(red: 0.685, green: 0.182, blue: 0.163)
    static let crust = Color(red: 0.39, green: 0.17, blue: 0.08)
}

extension Font {
    static func bun(_ size: CGFloat, _ weight: Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

struct Painting: View {
    let name: String
    var size: CGFloat?
    init(_ name: String, _ size: CGFloat? = nil) { self.name = name; self.size = size }
    var body: some View {
        Image(decorative: name)
            .resizable().interpolation(.high).scaledToFit()
            .frame(width: size, height: size)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct Press: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.quietGame) private var quiet
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.84 : 1)
            .scaleEffect(configuration.isPressed && !reduce && !quiet ? 0.964 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
            .contentShape(.rect)
    }
}

extension EnvironmentValues {
    @Entry var quietGame = false
}

struct Enamel: ViewModifier {
    var fill: Color
    var radius: CGFloat
    var depth: CGFloat
    var border: Color
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background {
            shape.fill(border).offset(y: depth)
            shape.fill(fill)
                .overlay(shape.inset(by: 2.4).stroke(.white.opacity(0.44), lineWidth: 1.3))
                .overlay(shape.strokeBorder(border, lineWidth: 2))
                .shadow(color: .cocoa.opacity(0.14), radius: 2, y: 2)
        }
    }
}

extension View {
    func enamel(_ color: Color = .vanilla, radius: CGFloat = 18, depth: CGFloat = 3, line: Color = .crust) -> some View {
        modifier(Enamel(fill: color, radius: radius, depth: depth, border: line))
    }
}

struct CoinLabel: View {
    let value: Int
    let language: Language
    var size: CGFloat = 20
    var compact: Bool = false
    var body: some View {
        HStack(spacing: 4) {
            Painting("coin", size * 1.15)
            Text(compact ? language.tillBalance(value) : language.number(value))
                .font(.bun(size, .heavy)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.62)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language("\(language.number(value)) \(value == 1 ? "coin" : "coins")","عدد العملات \(language.number(value))"))
    }
}

struct WarmButton: View {
    let title: String
    var art: String?
    var cookie: Cookie?
    var shade: Color = .mintLeaf
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            HStack {
                if let cookie { CookieArt(cookie:cookie).frame(width:33,height:33) }
                else if let art { Painting(art, 31) }
                Text(title).font(.headline.weight(.heavy)).multilineTextAlignment(.center)
            }
            .foregroundStyle(enabled && shade == .mintLeaf ? Color.white : .cocoa)
            .padding(.horizontal, 13).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 51)
            .enamel(enabled ? shade : .butter, radius: 17, depth: enabled ? 3 : 0)
        }
        .buttonStyle(Press())
    }
}

struct Ornament: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .bold)).foregroundStyle(Color.cocoa)
                .frame(width: 44, height: 44).enamel(.vanilla, radius: 22)
        }
        .buttonStyle(Press()).accessibilityLabel(label)
    }
}
