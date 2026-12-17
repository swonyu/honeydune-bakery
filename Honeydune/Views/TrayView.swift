import SwiftUI

struct TrayView: View {
    let desk: Counter
    let treat: Treat
    let height: CGFloat
    private var l: Language { desk.l }
    private var plate: Plate { desk.game.plates[treat.id] }
    private var known: Bool { desk.game.known(treat) }
    private var short: Bool { height < 107 }

    var body: some View {
        let count = plate.stock
        let active = desk.attention.contains(treat)
        let full = count >= desk.game.capacity
        let badgeColor: Color = count == 0 ? .cherry : .mintLeaf
        Button {
            desk.bake(treat)
        } label: {
            VStack(spacing: 1) {
                ZStack(alignment: .bottom) {
                    if known && count == 0 {
                        EmptyDish(food: treat, height: height, active: plate.batch != nil)
                    } else {
                        Painting("plate")
                            .frame(height: height * 0.317)
                            .shadow(color: Color.cocoa.opacity(0.24), radius: 2, y: 3)
                        Painting(treat.art)
                            .frame(height: height * 0.50)
                            .shadow(color: Color.cocoa.opacity(0.18), radius: 1, y: 2)
                            .opacity(known ? 1 : 0.52)
                            .padding(.bottom, height * 0.102)
                    }
                    if !known {
                        Painting("lock", short ? 25 : 30)
                            .padding(.bottom, 3)
                    }
                }
                .frame(maxWidth: .infinity)
                .overlay(alignment: .top) {
                    if let batch = plate.batch, desk.page == nil {
                        FreshBatch(batch: batch, chilled: treat == .milk || treat == .lemonade)
                            .frame(height: 33).offset(y: -9)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if known {
                        // A lone Arabic zero is a dot at this size. Spell it out
                        // so an empty dish is legible without relying on color.
                        let emptyWord = l == .ar && count == 0
                        Text(emptyWord ? "نفد" : l.number(count))
                            .font(.bun(emptyWord ? (short ? 12 : 14) : (short ? 14 : 16), .heavy))
                            .foregroundStyle(.white).monospacedDigit()
                            .frame(minWidth: emptyWord ? (short ? 33 : 38) : (short ? 22 : 26), minHeight: short ? 22 : 26)
                            .background(badgeColor, in: .capsule)
                            .overlay(Capsule().strokeBorder(Color.vanilla, lineWidth: 1.6))
                            .shadow(color: .cocoa.opacity(0.22), radius: 1, y: 1)
                            .padding(.trailing, 4)
                            .contentTransition(.numericText())
                    }
                }
                if let batch = plate.batch {
                    if desk.relaxed {
                        Text(l("Tap for tip", "اضغط لمكافأة"))
                            .font(.bun(short ? 13 : 15, .heavy)).lineLimit(1).minimumScaleFactor(0.76)
                            .frame(maxWidth: .infinity, minHeight: 28).enamel(.honey, radius: 13, depth: 2)
                    } else { TimingBar(batch: batch, language: l) }
                } else if known {
                    let make = l(treat.drink ? "Pour" : "Bake", treat.drink ? "حضّر" : "اخبز")
                    let amount = min(desk.game.quantity(treat), desk.game.capacity - count)
                    HStack(spacing: 4) {
                        if full { Image(systemName: "checkmark") }
                        Text(full ? l("Full", "ممتلئ") : "\(make) +\(l.number(amount))")
                            .lineLimit(1).minimumScaleFactor(0.73)
                    }
                    .font(.bun(short ? 13 : 15, .heavy))
                    .frame(maxWidth: .infinity, minHeight: short ? 24 : 29)
                    .foregroundStyle(count == 0 ? .white : Color.cocoa)
                    .enamel(full ? .lagoon : count == 0 ? .mintLeaf : .vanilla, radius: 13, depth: 2)
                } else {
                    if desk.game.canLearn(treat) {
                        CoinLabel(value: treat.cost, language: l, size: short ? 13 : 15)
                            .frame(maxWidth: .infinity, minHeight: short ? 24 : 29)
                            .enamel(.honey, radius: 13, depth: 2)
                    } else {
                        CoinLabel(value: treat.cost, language: l, size: short ? 13 : 15)
                            .frame(maxWidth: .infinity, minHeight: short ? 24 : 29)
                            .enamel(.butter, radius: 13, depth: 2)
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 3)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                if active {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.vanilla.opacity(0.48)).strokeBorder(Color.vanilla, lineWidth: 2)
                }
            }
        }
        .buttonStyle(Press())
        .accessibilityIdentifier("tray.\(treat.id)")
        .accessibilityLabel(l(treat.name))
        .accessibilityValue(description)
        .accessibilityHint(actionHelp)
    }

    private var description: String {
        if !known { return l("Locked, \(treat.cost) coins", "مقفل، \(l.number(treat.cost)) عملة") }
        let n = l.number(plate.stock)
        if plate.batch != nil { return l("\(n) in stock, preparing more", "المتاح \(n)، يجري تحضير المزيد") }
        return l("\(n) in stock", "المتاح \(n)")
    }
    private var actionHelp: String {
        if !known { return l("Show recipe details", "تفاصيل الوصفة") }
        if plate.batch != nil && desk.relaxed { return desk.timingTip }
        if plate.batch != nil { return l("Tap this plate when the marker reaches the star for a tip or wait for the batch to finish", "اضغط على الطبق عند وصول الخط إلى النجمة لمكافأة أو انتظر اكتمال التحضير") }
        return plate.stock < desk.game.capacity ? l("Make a batch", "حضّر دفعة") : l("Plate full", "الطبق ممتلئ")
    }
}

struct TimingBar: View {
    let batch: Batch
    let language: Language
    @Environment(\.quietGame) private var quiet
    var body: some View {
        TimelineView(.periodic(from: .now, by: quiet ? 0.12 : 1.0 / 30)) { context in
            let progress = batch.fraction(context.date.timeIntervalSince1970)
            let within = Batch.gold.contains(progress)
            GeometryReader { bounds in
                let width = max(0, bounds.size.width - 8)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.cocoa)
                    Capsule().fill(Color.lagoon).frame(width: max(0, progress * width))
                    RoundedRectangle(cornerRadius: 5).fill(Color.honey)
                        .frame(width: width * (Batch.gold.upperBound - Batch.gold.lowerBound))
                        .overlay {
                            Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Color.cocoa)
                        }
                        .offset(x: width * Batch.gold.lowerBound)
                    Capsule().fill(.white).stroke(Color.cocoa, lineWidth: 1.6)
                        .frame(width: 7, height: 26)
                        .offset(x: progress * width - 3)
                }
                .frame(height: 18)
                .padding(.horizontal, 4)
                .frame(height: bounds.size.height)
            }
            .frame(height: 28)
            .enamel(within ? .lagoon : .vanilla, radius: 14, depth: 2)
            .environment(\.layoutDirection, .leftToRight)
        }
    }
}
