import SwiftUI

struct MarketPage: View {
    let desk: Counter
    @State private var tab = 0
    private var l: Language { desk.l }
    private var options: [Upgrade] {
        switch tab {
        case 0: [.oven, .trays, .apron]
        case 1: [.baker, .runner]
        default: [.lanterns, .cloth, .garland]
        }
    }

    var body: some View {
        SegmentBar(titles: [l("Kitchen", "المطبخ"), l("Team", "الفريق"), l("Decor", "الزينة")], selected: $tab)
        if tab == 0 { BonusTicket(desk: desk, source: .trays) }
        if tab == 0 && desk.game.unlocked < 6, let treat = Treat(rawValue: desk.game.unlocked) {
            Button { desk.open(.recipe(treat)) } label: {
                HStack {
                    ItemRow(art: treat.art, title: l(treat.name), subtitle: l("Learn a new recipe","تعلّم وصفة جديدة"))
                    Image(systemName: "chevron.forward").font(.headline)
                }
                .padding(13).enamel(.butter, radius: 18, depth: 2)
            }
            .buttonStyle(Press())
            .accessibilityIdentifier("newRecipe")
        }
        if tab == 2 {
            WarmButton(title: l("Decorate the storefront", "زيّن واجهة المخبز"), art: "outdoor0", shade: .honey) {
                desk.open(.front(desk.game.district, .shop))
            }.accessibilityIdentifier("decor.front")
        }
        ForEach(options) { item in
            UpgradeRow(desk: desk, item: item)
            if item != options.last { Divider() }
        }
        if tab == 1 {
            Text(l("Team and branch earnings run for up to four hours while you’re away.", "يستمر دخل الفريق والفروع أربع ساعات كحد أقصى خلال غيابك."))
                .font(.footnote).multilineTextAlignment(.center)
        }
    }
}

private struct UpgradeRow: View {
    let desk: Counter
    let item: Upgrade
    var body: some View {
        let l = desk.l, b = desk.game, level = b.level(item)
        VStack(alignment: .leading, spacing: 12) {
            if item == .apron {
                WrappingShelf(desk: desk)
            } else {
                ItemRow(art: item.art, title: l(item.name), subtitle: l(item.benefit))
            }
            if let cost = b.cost(item) {
                if item.costs.count > 1 {
                    HStack(spacing: 5) {
                        ForEach(0..<item.costs.count, id: \.self) { index in
                            Capsule().fill(index < level ? Color.mintLeaf : .butter).frame(height: 6)
                        }
                    }.accessibilityHidden(true)
                }
                let isHire = (item == .baker || item == .runner) && level == 0
                let verb = item.decor ? l("Buy", "شراء") : isHire ? l("Hire", "توظيف") : l("Upgrade", "تطوير")
                WarmButton(title: "\(verb)  ·  \(l.number(cost))", art: "coin") { desk.purchase(item) }
                    .disabled(cost > b.coins)
                    .accessibilityIdentifier("buy.\(item.id)")
                    .accessibilityLabel("\(verb) \(l(item.name))")
                    .accessibilityValue(l("\(cost) coins. Level \(level) of \(item.costs.count)", "\(l.number(cost)) عملة، المستوى \(l.number(level)) من \(l.number(item.costs.count))"))
            } else if item.decor {
                let active = b.decorations.contains(item)
                WarmButton(title: active ? l("Put away","إزالة الزينة") : l("Display","عرض الزينة"), shade: .butter) {
                    desk.purchase(item)
                }.accessibilityIdentifier("wear.\(item.id)")
            } else {
                Label(item == .baker ? l("On the team", "ضمن الفريق") : l("Fully upgraded", "اكتمل التطوير"), systemImage: "checkmark.seal.fill")
                    .font(.headline).foregroundStyle(Color.mintLeaf)
            }
        }
    }
}

private struct WrappingShelf: View {
    let desk: Counter
    private var l: Language { desk.l }

    var body: some View {
        let game = desk.game
        let current = game.wrapping
        let level = game.level(.apron)
        VStack(alignment: .leading, spacing: 9) {
            Text(l(Upgrade.apron.name)).font(.headline.weight(.heavy))
            Text(l(Upgrade.apron.benefit)).font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                ForEach(Wrapping.allCases) { style in
                    let owned = style.id <= level, selected = current == style
                    Button {
                        if desk.game.choosePaper(style) {
                            desk.feedback(.tap)
                            desk.save()
                        }
                    } label: {
                        PaperBag(treats: [.croissant], seal: nil, paper: style, size: 43)
                            .padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 56)
                            .background(selected ? Color.lagoon.opacity(0.54) : Color.butter.opacity(0.34),
                                        in: .rect(cornerRadius: 15))
                            .overlay {
                                if selected {
                                    RoundedRectangle(cornerRadius: 15)
                                        .strokeBorder(Color.mintLeaf, lineWidth: 2.2)
                                }
                            }
                            .overlay(alignment: .topTrailing) {
                                if !owned {
                                    Painting("lock", 21).offset(x: 1, y: -3)
                                } else if selected {
                                    Image(systemName: "checkmark.circle.fill").font(.system(size: 17, weight: .black))
                                        .symbolRenderingMode(.palette).foregroundStyle(.white, Color.mintLeaf)
                                        .offset(x: 1, y: -3)
                                }
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(Press())
                    .disabled(!owned)
                    .accessibilityIdentifier("paper.\(style.id)")
                    .accessibilityLabel(l(style.title))
                    .accessibilityValue(owned ? l("Available", "متاح") :
                                            l("Unlock at level \(style.id)", "يفتح في المستوى \(l.number(style.id))"))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Text(level == 0 ? l("Next · Mint stripes", "التالي · خطوط النعناع") :
                    l("Using \(l(current.title).lowercased()) · +\(level * 3) per order",
                      "التغليف الحالي \(l(current.title)) · \(l.number(level * 3))+ لكل طلب"))
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("paper.current")
        }
    }
}
