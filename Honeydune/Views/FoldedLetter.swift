import SwiftUI

/// Perforations are cut into the outline so the color of the letter shows through.
private struct StampPaper: Shape {
    func path(in rect: CGRect) -> Path {
        var paper = Path()
        paper.move(to: .zero)
        func edge(_ from: CGPoint, _ to: CGPoint, _ n: Int) {
            let dx = (to.x-from.x)/Double(n)
            let dy = (to.y-from.y)/Double(n)
            for i in 0..<n {
                func point(_ offset: Double, inward: Double = 0) -> CGPoint {
                    CGPoint(x: from.x + (Double(i)+offset)*dx - dy*inward,
                            y: from.y + (Double(i)+offset)*dy + dx*inward)
                }
                paper.addLine(to: point(0.22))
                paper.addQuadCurve(to: point(0.78), control: point(0.5, inward: 0.72))
            }
            paper.addLine(to: to)
        }
        let w = rect.width, h = rect.height
        edge(.zero, CGPoint(x:w,y:0), 10)
        edge(CGPoint(x:w,y:0), CGPoint(x:w,y:h), 11)
        edge(CGPoint(x:w,y:h), CGPoint(x:0,y:h), 10)
        edge(CGPoint(x:0,y:h), .zero, 11)
        paper.closeSubpath()
        return paper
    }
}

private extension Regular {
    var stampInk: Color {
        switch self {
        case .fox, .bear, .duck: .mintLeaf
        case .hedgehog, .tabby, .rabbit: .cherry
        case .kitten, .camel, .pup: Color(red: 0.29, green: 0.29, blue: 0.55)
        }
    }
}

struct PortraitStamp: View {
    let guest: Regular
    let size: CGFloat

    var body: some View {
        ZStack {
            StampPaper()
                .fill(.white)
                .overlay(StampPaper().stroke(guest.stampInk.opacity(0.36),lineWidth:0.8))
                .shadow(color: .cocoa.opacity(0.20), radius: 1, x: 0, y: 1)
            Rectangle()
                .fill(LinearGradient(colors:[guest.stampInk.opacity(0.31), .vanilla], startPoint:.top, endPoint:.bottom))
                .overlay(Rectangle().strokeBorder(guest.stampInk, lineWidth: size * 0.022))
                .overlay(Rectangle().strokeBorder(guest.stampInk.opacity(0.44), lineWidth: size * 0.012).padding(size * 0.048))
                .padding(size * 0.083)
            Painting(guest.art, size * 0.76)
                .shadow(color: .cocoa.opacity(0.21), radius: 1, y: 1)
        }
        .frame(width:size, height:size * 1.1)
        .rotationEffect(.degrees(guest.id.isMultiple(of: 2) ? 6 : -5))
        .accessibilityHidden(true)
    }
}

private struct MailMark: View {
    var body: some View {
        Canvas { ctx, size in
            let ink = Color.caramel.opacity(0.52)
            let d = size.height
            for i in 0...2 {
                let y = d * (0.27 + Double(i)*0.21)
                var ripple = Path()
                ripple.move(to:CGPoint(x:0,y:y))
                ripple.addCurve(to: CGPoint(x:d*1.51,y:y), control1:CGPoint(x:d*0.5,y:y-d*0.28),
                                control2:CGPoint(x:d,y:y+d*0.27))
                ctx.stroke(ripple,with:.color(ink),style:.init(lineWidth:1.6,lineCap:.round))
            }
            let seal = CGRect(x:d*1.13,y:2,width:d-4,height:d-4)
            ctx.stroke(Path(ellipseIn:seal),with:.color(ink),lineWidth:1.8)
            ctx.stroke(Path(ellipseIn:seal.insetBy(dx:4,dy:4)),with:.color(ink),lineWidth:1)
            let n = seal.midX
            var palms = Path()
            palms.move(to:.init(x:n,y:d*0.68))
            palms.addLine(to:.init(x:n,y:d*0.42))
            for step in [-1.0, 1.0] {
                palms.move(to:.init(x:n,y:d*0.45))
                palms.addQuadCurve(to:.init(x:n + step*d*0.18, y:d*0.48),control:.init(x:n+step*4,y:d*0.25))
                palms.move(to:.init(x:n,y:d*0.46))
                palms.addQuadCurve(to:.init(x:n + step*d*0.15,y:d*0.58),control:.init(x:n+step*5,y:d*0.42))
            }
            ctx.stroke(palms,with:.color(ink),style:.init(lineWidth:2.1,lineCap:.round))
        }
        .frame(width: 92, height: 43)
        .rotationEffect(.degrees(-12))
        .accessibilityHidden(true)
    }
}

private struct TurnLetter: ViewModifier, Animatable {
    var angle: Double
    let back: Bool
    let sign: Double
    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        content
            .opacity((angle >= 90) == back ? 1 : 0)
            .rotation3DEffect(.degrees(sign * (angle - (back ? 180 : 0))), axis:(x:0,y:1,z:0), perspective:0.44)
    }
}

struct FoldedLetter: View {
    let desk: Counter
    let guest: Regular
    let returnToTop: () -> Void
    private var l: Language { desk.l }
    @State private var flipped = false
    @Environment(\.quietGame) private var quiet
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(spacing: 9) {
            ZStack {
                sheet(back: false)
                sheet(back: true)
            }
            Button {
                desk.feedback(.flip)
                withAnimation(quiet ? nil : .easeInOut(duration:0.46)) {
                    flipped.toggle()
                    if type >= .xxLarge { returnToTop() }
                }
                if UIAccessibility.isVoiceOverRunning {
                    let text = flipped ? guest.postscript : guest.note
                    AccessibilityNotification.Announcement(l(text)).post()
                }
            } label: {
                Label(flipped ? l("Read the front", "اقرأ وجه الرسالة") : l("Turn it over", "اقلب الرسالة"),
                      systemImage: "arrow.triangle.2.circlepath")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color.mintLeaf)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 46)
                    .contentShape(.rect)
            }
            .accessibilityIdentifier("letter.flip")
            .buttonStyle(Press())
        }
    }

    private func sheet(back: Bool) -> some View {
        let stampSize: CGFloat = type.isAccessibilitySize ? 62 : 72
        return VStack(spacing: 13) {
            if back {
                Text(l("P.S.", "بالمناسبة"))
                    .font(.title.bold().italic()).fontDesign(.serif)
                    .foregroundStyle(guest.stampInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l("From", "من")).font(.callout.weight(.bold)).foregroundStyle(Color.caramel)
                        Text(l(guest.name)).font(.title.weight(.black))
                    }
                    .fixedSize(horizontal:false, vertical:true)
                    .layoutPriority(1)
                    Spacer(minLength: 1)
                    PortraitStamp(guest:guest, size:stampSize)
                        .overlay(alignment:.bottomLeading) {
                            if type <= .xLarge {
                                MailMark()
                                    .scaleEffect(x: l == .ar ? -1 : 1, y: 1)
                                    .offset(x:-65,y:3)
                            }
                        }
                }
                .accessibilityElement(children:.ignore)
                .accessibilityLabel(l("From \(l(guest.name))", "من \(l(guest.name))"))
                .accessibilityAddTraits(.isHeader)
            }
            Text(l(back ? guest.postscript : guest.note))
                .font(.title3.weight(.medium)).fontDesign(.serif).lineSpacing(4)
                .foregroundStyle(Color.cocoa)
                .background(Color.white)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(back ? "letter.postscript" : "letter.message")
            Spacer(minLength: 0)
            if back {
                Painting(guest.pastime, 134)
                    .shadow(color: .cocoa.opacity(0.18),radius:2,y:3)
            } else {
                LetterTreasure(friend:guest)
                    .frame(width:165,height:124)
                    .shadow(color: .cocoa.opacity(0.18),radius:1.1,y:2)
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel(l(guest.keepsake))
                    .accessibilityAddTraits(.isImage)
                    .accessibilityIdentifier("letter.enclosure")
            }
        }
        .padding(.horizontal,21).padding(.vertical,20)
        .frame(maxWidth:.infinity, maxHeight:.infinity, alignment:.top)
        .background {
            RoundedRectangle(cornerRadius:7)
                .fill(.white)
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Color.caramel.opacity(0.4),lineWidth:1))
                .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(guest.stampInk.opacity(0.31),lineWidth:1).padding(7))
                .shadow(color: .cocoa.opacity(0.24), radius:3.5,y:4)
        }
        .modifier(TurnLetter(angle:flipped ? 180 : 0, back:back, sign:l == .ar ? -1 : 1))
        .accessibilityElement(children:.contain)
        .accessibilityHidden(back != flipped)
    }
}

