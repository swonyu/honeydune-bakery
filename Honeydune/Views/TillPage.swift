import SwiftUI

struct TillButton: View {
    let desk: Counter
    let size: CGFloat
    var counterWidth: CGFloat?

    var body: some View {
        let amount = desk.game.coins, l = desk.l
        Button { desk.open(.till) } label: {
            CoinLabel(value: amount, language: l, size: size, compact: counterWidth != nil)
                .padding(.horizontal, size <= 16 ? 7 : 11)
                .frame(minWidth: size <= 16 ? 74 : 82, minHeight: size > 20 ? 48 : 40)
                .enamel(.vanilla, radius: 20)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(Press())
        .frame(maxWidth: counterWidth)
        .accessibilityIdentifier("wallet")
        .accessibilityLabel(l("\(l.number(amount)) \(amount == 1 ? "coin" : "coins")", "رصيدك من العملات \(l.number(amount))"))
        .accessibilityHint(l("See receipts and team earnings", "عرض الإيصالات ودخل الفريق"))
    }
}

struct TillPage: View {
    let desk: Counter
    @State private var offset = 0
    @State private var tab = 0
    @Environment(\.dynamicTypeSize) private var type
    private var l: Language { desk.l }
    private var receipts: [TillSlip] { desk.game.slips }
    private var income: TeamIncome { desk.game.teamIncome }

    var body: some View {
        SegmentBar(titles: [l("Receipts", "الإيصالات"), l("Team income", "دخل الفريق")], selected: $tab)
        BonusTicket(desk: desk, source: .tips)
        if tab == 1 {
            team
        } else if !receipts.isEmpty {
            let index = max(0, receipts.count - 1 - offset)
            let receipt = receipts[index]
            HStack(spacing: 11) {
                turn(older: true, enabled: index > 0)
                VStack(spacing: 2) {
                    Text(index == receipts.count - 1 ? l("Latest sale", "آخر عملية بيع") :
                            l("Past sale", "عملية بيع سابقة"))
                        .font(.headline)
                    Text(l("Day \(l.number(receipt.day)) · Order \(l.number(receipt.id))",
                           "اليوم \(l.number(receipt.day)) · طلب \(l.number(receipt.id))"))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Color.caramel)
                }
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("till.label")
                .frame(maxWidth: .infinity)
                turn(older: false, enabled: offset > 0)
            }
            SalePaper(receipt: receipt, l: l).id(receipt.id)
            if receipts.count > 1 {
                Text(l("The till keeps your last eight receipts.", "يحتفظ الصندوق بآخر ثمانية إيصالات."))
                    .font(.footnote.weight(.medium)).multilineTextAlignment(.center)
            }
        } else {
            firstSlip
        }
    }

    private func turn(older: Bool, enabled: Bool) -> some View {
        let name = older ? l("Older receipt", "إيصال أقدم") : l("Newer receipt", "إيصال أحدث")
        return Ornament(symbol: older ? "chevron.backward" : "chevron.forward", label: name) {
            guard enabled else { return }
            offset += older ? 1 : -1
            desk.feedback(.flip)
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.46)
        .accessibilityIdentifier(older ? "till.older" : "till.newer")
    }

    private var firstSlip: some View {
        VStack(spacing: 16) {
            ZStack(alignment: .bottomTrailing) {
                Painting("shop", 108)
                Painting("coin", 41).offset(x: 5, y: 1)
            }
            Text(verbatim: desk.game.bakeryName(l)).font(.title3.weight(.black))
            Perforation()
            Text(l("Your next sale prints a receipt here.", "أول طلب تبيعه من الآن يطبع إيصالًا هنا."))
                .font(.headline)
            Text(l("Each ticket already includes the tips you’ll earn. Tap a guest with a green check to serve them.",
                   "قيمة الطلب تشمل المكافآت. اضغط على الزبون بعلامة صح خضراء لتقديم طلبه."))
                .font(.body)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 29).padding(.horizontal, 23)
        .background { ShopReceipt().fill(.white).shadow(color: .cocoa.opacity(0.14), radius: 4, y: 4) }
    }

    @ViewBuilder private var team: some View {
        let n = l.number(income.total)
        let count = l.number(income.total * Bakery.awayLimit)
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 11)) : AnyLayout(HStackLayout(spacing: 18))
        layout {
            Painting("runner", 99)
            VStack(alignment: type.isAccessibilitySize ? .center : .leading, spacing: 7) {
                Text(l("\(n) \(income.total == 1 ? "coin" : "coins") a minute", "\(n) عملة في الدقيقة"))
                    .font(.title3.weight(.black))
                    .accessibilityIdentifier("till.rate")
                if income.total > 0 {
                    Text(l("Up to \(count) coins in four hours away.",
                           "حتى \(count) عملة خلال أربع ساعات من غيابك."))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(l("Hire Pip in Upgrades or open a second shop to earn coins while you’re away.",
                           "وظّف بيب من قسم التطوير أو افتح مخبزًا ثانيًا لتكسب عملات وأنت بعيد."))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(type.isAccessibilitySize ? .center : .leading)
            if !type.isAccessibilitySize { Spacer(minLength: 0) }
        }
        VStack(alignment: .leading, spacing: 13) {
            let b = desk.game
            Text(l("Every minute", "كل دقيقة")).font(.headline.weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            Perforation()
            teamLine("parcel", l(Upgrade.runner.name), l("4 coins per level", "٤ عملات لكل مستوى"), income.runner)
            teamLine("shop", l("Extra shops", "الفروع الإضافية"), l("Earlier bakeries keep selling", "تواصل المخابز السابقة البيع"), income.shops)
            if income.boxes > 0 || b.unlocked == 6 {
                teamLine("basket", l("Delivery routes", "مسارات التوصيل"), l("2 per completed route", "عملتان لكل مسار مكتمل"), income.boxes)
                teamLine("star", l("Shop stars", "نجوم الفروع"), l("2 per three-star shop", "عملتان لكل فرع بثلاث نجوم"), income.stars)
            }
            if income.boats > 0 || b.crowned {
                teamLine("skiff0", l("Bakery boats", "قوارب المخبز"), l("1 per new voyage", "عملة لكل رحلة جديدة"), income.boats)
            }
        }
        .padding(.vertical, 23).padding(.horizontal, 16)
        .background { ShopReceipt().fill(.white).shadow(color: .cocoa.opacity(0.12), radius: 4, y: 4) }
    }

    private func teamLine(_ art: String, _ label: String, _ explanation: String, _ value: Int) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5)) : AnyLayout(HStackLayout(spacing: 11))
        return layout {
            Painting(art, 41)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.body.weight(.heavy))
                Text(explanation).font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
            CoinLabel(value: value, language: l, size: type.isAccessibilitySize ? 23 : 17)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l("\(label), \(value) per minute. \(explanation)", "\(label)، \(l.number(value)) في الدقيقة. \(explanation)"))
    }
}

private struct SalePaper: View {
    let receipt: TillSlip
    let l: Language
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.quietGame) private var quiet
    @State private var stamped = false

    var body: some View {
        VStack(spacing: 12) {
            let flex = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
            flex {
                Painting(receipt.guest.happy, 66)
                    .overlay(alignment: .bottom) {
                        let style = receipt.paper ?? Wrapping(rawValue: receipt.wrapping) ?? .paper
                        PaperBag(treats: receipt.treats, seal: receipt.design, paper: style, size: 26)
                    }
                VStack(alignment: type.isAccessibilitySize ? .center : .leading, spacing: 3) {
                    Text(l(receipt.guest.name)).font(.title3.weight(.black))
                    Text(l(receipt.district.name)).font(.subheadline.weight(.semibold))
                }
                if !type.isAccessibilitySize { Spacer(minLength: 2) }
                stamp
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("till.guest")
            Perforation()
            ForEach(receipt.treats) { food in
                HStack(spacing: 9) {
                    Painting(food.art, 32)
                    row(l(food.name), food.price)
                }
            }
            let rate = l.number(receipt.district.id * 25)
            row(l("Menu prices · +\(rate)%", "أسعار القائمة · \(rate)٪ إضافية"), receipt.locationPrice, extra: true)
            if let cookie = receipt.cookie {
                HStack(spacing: 9) {
                    if let design = receipt.design {
                        CookieArt(cookie: design).frame(width: 32, height: 32)
                    } else { Painting("biscuit", 32) }
                    row(l("Your cookie", "بسكويتتك"), cookie.value)
                }
            }
            additions
            Perforation()
            flex {
                Text(l("Total paid", "إجمالي المبلغ")).font(.headline.weight(.bold))
                if !type.isAccessibilitySize { Spacer(minLength: 2) }
                CoinLabel(value: receipt.total, language: l, size: type.isAccessibilitySize ? 28 : 23)
                    .accessibilityIdentifier("till.paid")
            }
        }
        .font(.body.weight(.medium))
        .padding(.horizontal, 20).padding(.vertical, 24)
        .background { ShopReceipt().fill(.white).shadow(color: .cocoa.opacity(0.12), radius: 4, y: 4) }
        .task {
            guard !quiet else { return }
            do {
                try await Task.sleep(for: .milliseconds(135))
                withAnimation(.spring(duration: 0.235, bounce: 0.21)) { stamped = true }
            } catch { return }
        }
    }

    private var stamp: some View {
        Text(l("PAID", "مدفوع"))
            .font(.subheadline.weight(.black))
            .tracking(l == .en ? 1.1 : 0)
            .foregroundStyle(Color.mintLeaf)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.mintLeaf, lineWidth: 2)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.mintLeaf.opacity(0.58), lineWidth: 1).padding(3.6))
            }
            .fixedSize()
            .rotationEffect(.degrees(-8))
            .scaleEffect(stamped || quiet ? 1 : 1.34)
            .opacity(stamped || quiet ? 1 : 0)
    }

    @ViewBuilder private var additions: some View {
        row(l(receipt.district.bonusName), receipt.houseBonus, extra: true)
        row(l(Upgrade.apron.name), receipt.wrappingTip, extra: true)
        row(l(Special.tips.name), receipt.dailyTip, extra: true)
        row(l("Regular’s tip", "مكافأة زبون دائم"), receipt.loyalTip, extra: true)
        row(l("Friend at the door", "صديق عند الباب"), receipt.friendTip, extra: true)
        row(l("Mystery order", "طلب غامض"), receipt.clueTip, extra: true)
    }

    @ViewBuilder private func row(_ name: String, _ value: Int, extra: Bool = false) -> some View {
        if value > 0 {
            let amount = l.number(value)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(name).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(extra ? l("+\(amount)", "\(amount)+") : amount)
                    .fontWeight(.bold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
            }
            .foregroundStyle(extra ? Color.mintLeaf : .cocoa)
            .accessibilityElement(children: .combine)
        }
    }
}
