import SwiftUI

struct GiftBoxPage: View {
    let desk: Counter
    let order: BoxOrder
    @State private var selected: Int?
    @State private var hint = false
    @Environment(\.dynamicTypeSize) private var type
    private var l: Language { desk.l }
    private var layout: [Treat] { desk.game.arrangement(order) }
    private var suggestion: (Int, Int)? { hint ? order.suggestedSwap(layout) : nil }

    var body: some View {
        let solved = order.solved(layout)
        let missing = order.district.menu.filter { desk.game.plates[$0.id].stock == 0 }
        let compact = !type.isAccessibilitySize
        VStack(spacing: compact ? 12 : 20) {
            VStack(spacing: 7) {
                HStack(spacing: 10) {
                    Painting(order.regular.art, compact ? 62 : 75)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(l(order.title)).font(.headline.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
                        Text(order.number >= 3 ? l("Extra delivery", "توصيلة إضافية") :
                             l("Delivery \(order.number + 1) of 3", "توصيلة \(l.number(order.number + 1)) من ٣"))
                            .font(.subheadline.weight(.medium))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if compact { CoinLabel(value: order.reward, language: l, size: 18).fixedSize() }
                }
                if !compact { CoinLabel(value: order.reward, language: l, size: 23) }
            }
            Text(prompt).font(.subheadline.weight(.heavy))
                .foregroundStyle(solved ? Color.mintLeaf : .cocoa).multilineTextAlignment(.center)
                .accessibilityIdentifier("box.prompt")
            TreatBox(layout: layout, l: l, selected: selected, suggestion: suggestion,
                     touch: choose, move: move)
                .disabled(solved)
            if solved {
                packButton(missing)
            }
            VStack(spacing: 1) {
                ForEach(order.rules.indices, id: \.self) { i in
                    ruleLine(order.rules[i], i)
                    if i < order.rules.count - 1 { Divider() }
                }
            }
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(Color.white.opacity(0.77), in: .rect(cornerRadius: 17))
            if !solved {
                if let suggestion {
                    WarmButton(title: l("Swap the highlighted treats", "بدّل الصنفين المضيئين"), shade: .honey) {
                        move(suggestion.0, suggestion.1)
                    }.accessibilityIdentifier("apply.hint")
                } else {
                    WarmButton(title: l("Show a move", "اقترح حركة"), shade: .butter) {
                        selected = nil
                        hint = true
                        desk.feedback(.tap)
                    }.accessibilityIdentifier("hint")
                }
                Text(l("Each box uses one serving of every treat. Prepare anything missing after you solve it.",
                       "تحتاج كل علبة حصة من كل صنف. تقدر تحضّر الناقص بعد ترتيبها."))
                    .font(.footnote).multilineTextAlignment(.center)
            }
        }
    }

    private var prompt: String {
        if order.solved(layout) { return l("A perfect match!", "الترتيب صحيح!") }
        if let (a, b) = suggestion {
            return l("Swap \(l(layout[a].name).lowercased()) and \(l(layout[b].name).lowercased()).",
                     "بدّل بين \(l(layout[a].name)) و\(l(layout[b].name)).")
        }
        if selected != nil { return l("Now tap the other treat.", "اضغط الآن على الصنف الثاني.") }
        return l("Tap two treats to swap their places.", "اضغط على صنفين لتبدّل بينهما.")
    }

    private func choose(_ index: Int) {
        if let selected, selected != index { move(selected, index) }
        else {
            selected = selected == index ? nil : index
            hint = false
            desk.feedback(.tap)
        }
    }

    private func move(_ i: Int, _ j: Int) {
        guard desk.game.swap(i, j, in: order) else { return }
        selected = nil
        hint = false
        desk.feedback(order.solved(layout) ? .perfect : .flip)
        desk.save()
    }

    private func ruleLine(_ rule: BoxRule, _ index: Int) -> some View {
        let (a, b) = rule.at(order.target)
        let fulfilled = rule.satisfied(layout, goal: order.target)
        let text = l(rule.instruction)
        let status = fulfilled ? l("Matched", "صحيح") : l("Still needed", "غير مكتمل")
        let phrase = [l(a.name), text, b.map { l($0.name) }].compactMap { $0 }.joined(separator: " ")
        return HStack(spacing: 8) {
            Image(systemName: fulfilled ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(fulfilled ? Color.mintLeaf : Color.caramel)
                .frame(width: 23)
            if type.isAccessibilitySize {
                Text(phrase).font(.body.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Painting(a.art, 35)
                Text(text).font(.subheadline.weight(.bold)).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true)
                if let b { Painting(b.art, 35) }
                else { Color.clear.frame(width: 35, height: 1) }
            }
        }
        .frame(minHeight: 39)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(phrase).accessibilityValue(status)
        .accessibilityIdentifier("rule.\(index)")
    }

    @ViewBuilder private func packButton(_ missing: [Treat]) -> some View {
        if missing.isEmpty {
            WarmButton(title: l("Send box  ·  +\(l.number(order.reward))", "أرسل العلبة  ·  +\(l.number(order.reward))"), art: "parcel") {
                if desk.game.ship(order, now: Counter.now) {
                    desk.save()
                    desk.feedback(.reward)
                    desk.page = .packed(order)
                }
            }.accessibilityIdentifier("send.box")
        } else {
            let inOven = missing.allSatisfy { desk.game.plates[$0.id].batch != nil }
            let title = inOven ? l("Getting the last treats ready…", "نحضّر آخر الأصناف…") :
                l("Prepare missing treats", "حضّر الأصناف الناقصة")
            WarmButton(title: title, art: "oven") {
                for food in missing { desk.game.start(food, now: Counter.now) }
                desk.feedback(.bake)
                desk.save()
            }
            .disabled(inOven)
            .accessibilityIdentifier("prep.box")
        }
    }
}

struct TreatBox: View {
    let layout: [Treat]
    let l: Language
    var selected: Int?
    var suggestion: (Int, Int)?
    var touch: ((Int) -> Void)?
    var move: ((Int, Int) -> Void)?
    @Environment(\.quietGame) private var quiet
    @GestureState private var dragging: Drag?
    private struct Drag {
        let index: Int
        let delta: CGSize
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width / 3, height = proxy.size.height / 2
            ZStack {
                ForEach(0..<6, id: \.self) { index in
                    let picked = index == selected || suggestion?.0 == index || suggestion?.1 == index
                    RoundedRectangle(cornerRadius: 11)
                        .fill(picked ? Color.lagoon : Color.vanilla)
                        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(picked ? Color.mintLeaf : Color.caramel.opacity(0.64), lineWidth: picked ? 3.5 : 1.5))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.caramel.opacity(0.26), style: StrokeStyle(lineWidth: 1.4, dash: [2, 4]))
                                .padding(5)
                        }
                        .frame(width: width - 4, height: height - 4)
                        .position(center(index, width, height))
                        .accessibilityHidden(true)
                }
                ForEach(layout) { treat in
                    if let index = layout.firstIndex(of: treat) {
                        let held = dragging?.index == index
                        Button { touch?(index) } label: {
                            Painting(treat.art)
                                .padding(9)
                                .shadow(color: Color.cocoa.opacity(0.23), radius: 2, y: 3)
                                .frame(width: width, height: height)
                                .contentShape(.rect)
                        }
                        .buttonStyle(Press())
                        .accessibilityLabel("\(l(BoxRule.positions[index])), \(l(treat.name))")
                        .accessibilityAddTraits(index == selected ? .isSelected : [])
                        .accessibilityHint(l("Tap a second treat to swap them.", "اضغط على صنف ثانٍ للتبديل."))
                        .accessibilityIdentifier("slot.\(index)")
                        .position(center(index, width, height))
                        .offset(held ? dragging?.delta ?? .zero : .zero)
                        .zIndex(held ? 2 : index == selected ? 1 : 0)
                        .simultaneousGesture(drag(index, width, height))
                    }
                }
            }
            .coordinateSpace(name: "parchment")
            .animation(quiet ? nil : .spring(duration: 0.32, bounce: 0.12), value: layout)
        }
        .aspectRatio(1.66, contentMode: .fit)
        .padding(9)
        .background(Color.butter, in: .rect(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.caramel, lineWidth: 3))
        .padding(4)
        .enamel(.honey, radius: 21, depth: 4)
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(touch != nil)
        .accessibilityHidden(touch == nil)
    }

    private func center(_ i: Int, _ w: CGFloat, _ h: CGFloat) -> CGPoint {
        CGPoint(x: (CGFloat(i % 3) + 0.5) * w, y: (CGFloat(i / 3) + 0.5) * h)
    }

    private func drag(_ index: Int, _ w: CGFloat, _ h: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .named("parchment"))
            .updating($dragging) { gesture, state, _ in
                state = Drag(index: index, delta: gesture.translation)
            }
            .onEnded { value in
                guard w > 0, h > 0, value.location.x >= 0, value.location.x < w * 3,
                      value.location.y >= 0, value.location.y < h * 2 else { return }
                let target = 3 * Int(value.location.y / h) + Int(value.location.x / w)
                if target != index { move?(index, target) }
            }
    }
}

struct BoxReceipt: View {
    let desk: Counter
    let order: BoxOrder
    var body: some View {
        let l = desk.l
        TreatBox(layout: order.target, l: l).frame(maxWidth: 260)
        HStack(spacing: 8) {
            Painting(order.regular.happy, 102)
            VStack(alignment: .leading, spacing: 5) {
                Text(l(order.regular.name)).font(.headline.weight(.black))
                Text(l(order.reply)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14).enamel(.white)
        CoinLabel(value: order.reward, language: l, size: 29)
        if order.number == 2 {
            Text(l("Delivery route complete. This bakery now earns two extra coins a minute, and a new box arrives each game day.",
                   "اكتمل مسار التوصيل. يكسب هذا الفرع عملتين إضافيتين في الدقيقة وتصلك علبة جديدة كل يوم في اللعبة."))
                .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
        }
        WarmButton(title: l("Back to the counter", "العودة للمخبز")) { desk.dismissPage() }
            .accessibilityIdentifier("done.box")
        BonusTicket(desk: desk, source: .box(order))
    }
}

