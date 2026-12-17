import SwiftUI

private extension CookiePrice {
    func label(_ district: District, _ l: Language) -> String {
        switch self {
        case .counter: l("Any order", "مع أي طلب")
        case .drink: l("With a drink", "مع مشروب")
        case .local:
            switch district {
            case .palm: l("With a date bun", "مع خبزة التمر")
            case .rose: l("With a rose macaron", "مع ماكرون الورد")
            case .pier: l("With lemon fizz", "مع ليمون بالنعناع")
            case .mountain: l("With carob fudge", "مع كيكة الخروب")
            case .palace: l("With star cake", "مع كيكة النجمة")
            }
        }
    }
}

/// Stock is shared by all branches. The preview shows demand for the selected
/// price before the player commits coins or changes a live offer.
struct CookieTray: View {
    let desk: Counter
    @State private var choice: CookiePrice?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.quietGame) private var quiet
    private var b: Bakery { desk.game }
    private var l: Language { desk.l }
    private var tray: CookieStand { b.stall }
    private var selected: CookiePrice { choice ?? tray.price }
    private var onSale: Bool { tray.stock > 0 }
    private var buyers: [Order] { b.orders.filter { selected.fits($0, at: b.district) } }
    private var labelForTray: String {
        if onSale {
            return l("\(tray.stock) of 6 cookies left", "متبقّي \(l.number(tray.stock)) من ٦ بسكويتات")
        }
        return l("Bake a batch of six", "اخبز ٦ بسكويتات")
    }

    var body: some View {
        if let design = tray.design ?? b.album.signature, b.canOffer(.counter) {
            VStack(spacing: 10) {
                BakingTin(design: design, remaining: onSale ? tray.stock : CookieStand.quantity)
                    .frame(maxWidth: 302)
                    .accessibilityHidden(true)
                Text(labelForTray).font(.title3.weight(.black))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("tin.remaining")
                if onSale && design != b.album.signature {
                    Text(l("Your new drawing goes on the next batch.", "رسمتك الجديدة بتكون على الدفعة الجاية."))
                        .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                }
            }
            VStack(spacing: 5) {
                Text(l("Price per cookie", "سعر البسكويتة"))
                    .font(.headline.weight(.heavy)).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                ForEach(CookiePrice.allCases) { price in
                    priceRow(price)
                }
            }
            customers
            VStack(spacing: 10) {
                action
                Text(l("Each matching order gets one automatically while supplies last. Change the price for free anytime.",
                       "تُضاف بسكويتة لكل طلب مناسب حتى نفاد الكمية. تقدر تغيّر السعر مجانًا في أي وقت."))
                    .multilineTextAlignment(.center).font(.subheadline.weight(.medium))
            }
            if b.stand != nil { ledger }
        } else {
            WarmButton(title: l("Design my cookie", "صمّم بسكويتتي")) { desk.open(.piping(nil)) }
        }
    }

    private func priceRow(_ price: CookiePrice) -> some View {
        let open = b.canOffer(price)
        let marked = price == selected
        let label = price.label(b.district, l)
        let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5)) : AnyLayout(HStackLayout(spacing: 9))
        return Button {
            guard open else { return }
            desk.feedback(.tap)
            withAnimation(quiet ? nil : .easeOut(duration: 0.16)) { choice = price }
        } label: {
            HStack(spacing: 11) {
                Image(systemName: !open ? "lock.fill" : marked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 23, weight: .semibold))
                    .frame(width: 25).foregroundStyle(marked ? Color.mintLeaf : .caramel)
                line {
                    Text(label).font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    CoinLabel(value: price.value, language: l, size: 19)
                }
            }
            .frame(minHeight: 42)
            .padding(.vertical, 5).padding(.horizontal, 12)
            .background(marked ? Color.lagoon.opacity(0.57) : .clear, in: .rect(cornerRadius: 15))
            .overlay { if marked { RoundedRectangle(cornerRadius: 15).strokeBorder(Color.mintLeaf, lineWidth: 2) } }
        }
        .buttonStyle(Press()).disabled(!open)
        .accessibilityLabel(l("\(label), \(price.value) coins", "\(label)، \(l.number(price.value)) عملة"))
        .accessibilityValue(open ? "" : l("Learn the date bun recipe first", "تعلّم وصفة خبزة التمر أولًا"))
        .accessibilityAddTraits(marked ? .isSelected : [])
        .accessibilityIdentifier("tin.price.\(price.value)")
    }

    private var customers: some View {
        let ready = buyers
        let names = ready.map { l($0.guest.name) }.joined(separator: l(", ", "، "))
        let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 9)) : AnyLayout(HStackLayout(spacing: 14))
        let summary = ready.isEmpty ? l("No takers right now", "لا أحد يرغب بها الآن") :
            l("\(ready.count) of 3 \(ready.count == 1 ? "wants" : "want") one", "يرغب بها \(l.number(ready.count)) من ٣")
        return line {
            HStack(spacing: 3) {
                ForEach(b.orders) { order in
                    let wantsOne = ready.contains(order)
                    Painting(wantsOne ? order.guest.happy : order.guest.art, 42)
                        .opacity(wantsOne ? 1 : 0.47)
                        .overlay(alignment: .bottomTrailing) {
                            if wantsOne {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .symbolRenderingMode(.palette).foregroundStyle(.white, Color.mintLeaf)
                                    .background(.white, in: .circle)
                            }
                        }
                }
            }
            Text(summary).font(.subheadline.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityValue(names)
        .accessibilityIdentifier("tin.buyers")
    }

    @ViewBuilder private var action: some View {
        if onSale {
            let changed = tray.price != selected
            WarmButton(title: changed ? l("Set price to \(selected.value) coins", "حدّد السعر بـ\(l.number(selected.value)) عملة") :
                        l("Back to the counter", "العودة للمخبز")) {
                if changed { desk.startSelling(at: selected) }
                else { desk.dismissPage() }
            }
            .accessibilityIdentifier("tin.reprice")
        } else {
            let enough = b.coins >= CookieStand.cost
            let cost = CookieStand.cost
            WarmButton(title: l("Bake 6 for \(cost) coins", "اخبز ٦ مقابل \(l.number(cost)) عملة"), art: "oven") {
                desk.startSelling(at: selected)
            }
            .disabled(!enough).accessibilityIdentifier("tin.bake")
            if !enough {
                let missing = cost - b.coins
                Text(l("Earn \(missing) more \(missing == 1 ? "coin" : "coins") first", "تحتاج \(l.number(missing)) عملة إضافية"))
                    .font(.subheadline.weight(.bold))
            }
        }
    }

    private var ledger: some View {
        VStack(spacing: 11) {
            Perforation()
            Text(l("Cookie sales", "مبيعات البسكويت"))
                .font(.headline.weight(.heavy)).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            row(l("Sold", "الكمية المباعة"), tray.sold, "sold")
            row(l("Sales in coins", "قيمة المبيعات"), tray.revenue, "gross")
            row(l("Baking costs", "تكلفة الخَبز"), tray.revenue - tray.netProfit, "costs")
            row(l("Profit so far", "الربح حتى الآن"), tray.netProfit, "net")
                .foregroundStyle(tray.netProfit < 0 ? Color.cherry : Color.mintLeaf)
        }
    }

    private func row(_ label: String, _ number: Int, _ tag: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.body.weight(.semibold))
            Spacer(minLength: 3)
            Text(l.number(number)).font(.headline.weight(.bold)).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label).accessibilityValue(l.number(number))
        .accessibilityIdentifier("tin.\(tag)")
    }
}

private struct BakingTin: View {
    let design: Cookie
    let remaining: Int
    var body: some View {
        GeometryReader { bounds in
            let unit = bounds.size.width / 3.6
            let gap = unit / 9
            let rim = RoundedRectangle(cornerRadius: unit / 3, style: .continuous)
            VStack(spacing: gap) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<3, id: \.self) { col in
                            let spot = row * 3 + col
                            ZStack {
                                Circle()
                                    .fill(Color.inkWell)
                                    .overlay { Circle().strokeBorder(Color.butter, style: StrokeStyle(lineWidth: 2, dash: [1.5, 3])) }
                                    .shadow(color: Color.black.opacity(0.32), radius: 1, y: -2)
                                if spot < remaining {
                                    CookieArt(cookie: design)
                                        .rotationEffect(.degrees([3,-6,5,-3,6,-4][spot]))
                                        .shadow(color: .black.opacity(0.28), radius: 1.7, y: 2)
                                }
                            }.frame(width: unit, height: unit)
                        }
                    }
                }
            }
            .frame(width: bounds.size.width, height: bounds.size.height)
            .background {
                rim.fill(Color.crust).offset(y: 4)
                rim.fill(LinearGradient(colors: [Color.lagoon, Color.mintLeaf, Color.lagoon], startPoint: .topLeading, endPoint: .bottomTrailing))
                rim.strokeBorder(Color.crust, lineWidth: 2)
                rim.inset(by: 3).strokeBorder(Color.butter, lineWidth: 1.5)
                rim.inset(by: 7).fill(Color.mintLeaf)
            }
            .shadow(color: .cocoa.opacity(0.14), radius: 3.5, y: 4)
        }
        .aspectRatio(1.45, contentMode: .fit)
    }
}

private extension Color {
    static let inkWell = Color(red: 0.066, green: 0.26, blue: 0.236)
}
