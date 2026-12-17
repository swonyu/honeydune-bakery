import SwiftUI

/// With the largest text sizes, the same counter becomes a single reading
/// column. The player can serve any order without managing the trays by hand.
struct ExpandedCounter: View {
    let desk: Counter
    private var l: Language { desk.l }
    private var game: Bakery { desk.game }
    @Environment(\.quietGame) private var quiet

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 18) {
                    masthead
                    Button { desk.open(desk.guide.page) } label: {
                        HStack {
                            Painting(desk.guide.art ?? "toque", 38)
                            Text(desk.guide.text).frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "chevron.forward").font(.headline)
                        }.font(.body.weight(.bold)).padding(12).enamel(.butter)
                    }.buttonStyle(Press()).accessibilityIdentifier("guide")
                    if let box = game.box {
                        WarmButton(title: l("Gift box", "علبة هدية"), art: "parcel", shade: .honey) { desk.open(.packing(box)) }
                            .accessibilityIdentifier("gift.box")
                    }
                    Menu {
                        jump(l("Guests", "الزبائن"), "guests", reader)
                        jump(l("Plates", "الأطباق"), "plates", reader)
                        jump(l("Bakery tools", "أدوات المخبز"), "tools", reader)
                    } label: {
                        Label(l("Jump to", "انتقل إلى"), systemImage: "list.bullet")
                            .font(.headline).padding(9).frame(maxWidth: .infinity, minHeight: 50)
                            .enamel(.vanilla)
                    }.accessibilityIdentifier("jump")
                    section(l("Guests", "الزبائن"), id: "guests")
                    ForEach(0..<3, id: \.self) { lane in customer(lane) }
                    section(l("Plates", "الأطباق"), id: "plates")
                    ForEach(game.menu) { food in plate(food) }
                    section(l("Bakery tools", "أدوات المخبز"), id: "tools")
                    tool(.shop, "shop", l("Upgrades", "تطوير"), "shop")
                    tool(.map, "map", l("Map", "الخريطة"), "map")
                    tool(.cookies, "biscuit", l("Cookies", "بسكويت"), "cookies")
                    if game.stall.stock > 0 {
                        let amount = l.number(game.stall.stock)
                        tool(.selling, "coin", l("Cookie prices · \(amount) left", "أسعار البسكويت · المتبقي \(amount)"), "tin.open")
                    }
                    tool(.journal, "journal", l("Journal", "اليوميات"), "journal")
                    Button { scroll("guests", reader) } label: {
                        Label(l("Back to guests", "العودة للزبائن"), systemImage: "arrow.up")
                            .font(.headline).frame(minHeight: 48)
                    }.buttonStyle(Press())
                }
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 28)
            }
        }
        .foregroundStyle(Color.cocoa)
        .background(Color.vanilla.ignoresSafeArea())
    }

    private var masthead: some View {
        VStack(spacing: 15) {
            HStack {
                Sign(book: game.album, size: 49)
                Spacer()
                TillButton(desk: desk, size: 24)
                Spacer()
                Ornament(symbol: "gearshape.fill", label: l("Settings", "الإعدادات")) { desk.open(.settings) }
                    .accessibilityIdentifier("settings")
            }
            .padding(.horizontal, 12)
            .frame(height: 132, alignment: .center)
            .background {
                Image(decorative: game.district.art).resizable().scaledToFill()
            }.clipShape(.rect(cornerRadius: 19))
            Button { desk.open(.front(game.district, .shop)) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l(game.district.name)).font(.title2.weight(.black))
                    Text(l("Day \(game.day) · \(game.dayServed) of \(game.dayGoal) served",
                           "اليوم \(l.number(game.day)) · خدمت \(l.number(game.dayServed)) من \(l.number(game.dayGoal))"))
                        .font(.body.weight(.semibold))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            }.buttonStyle(Press())
                .accessibilityLabel(l("\(l(game.district.name)), Day \(game.day), served \(game.dayServed) of \(game.dayGoal)",
                                      "\(l(game.district.name))، اليوم \(l.number(game.day))، خدمت \(l.number(game.dayServed)) من \(l.number(game.dayGoal))"))
                .accessibilityHint(l("See your storefront and shop stars", "اعرض واجهة المخبز ونجوم الفرع"))
                .accessibilityIdentifier("today")
        }
    }

    private func customer(_ lane: Int) -> some View {
        let sale = desk.sales[lane]
        let order = sale?.order ?? game.orders[lane]
        let state = game.state(of: order)
        let clue = state == .mystery
        let price = sale?.coins ?? game.total(order)
        let name = l(order.guest.name)
        let offer = sale == nil ? game.cookiePrice(for: order) : sale?.cookiePrice
        let treats = order.treats.map { l($0.name) }.joined(separator: l(", ", "، ")) +
            (offer.map { l(", includes your \($0.value)-coin cookie", "، مع بسكويتتك بـ\(l.number($0.value)) عملة") } ?? "")
        let prompt = sale != nil ? l("Served", "تم التقديم") : l(state.action)
        let status = sale != nil ? l("Served", "تم التقديم") : l(state.description)
        return Button { desk.serve(lane) } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 12) {
                    Painting(sale == nil ? order.guest.art : order.guest.happy, 78)
                    Text(name).font(.headline.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
                }
                if !clue {
                    HStack(spacing: 5) {
                        ForEach(order.treats) { item in Painting(item.art, 51) }
                        if offer != nil, let design = game.stall.design ?? game.album.signature {
                            CookieArt(cookie: design).frame(width: 46, height: 46)
                        }
                    }
                    Text(treats).font(.body).fixedSize(horizontal: false, vertical: true)
                } else { Text(l("Mystery order", "طلب غامض")).font(.body) }
                CoinLabel(value: price, language: l, size: 22)
                Text(prompt).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(.white).padding(6).background(Color.mintLeaf, in: .rect(cornerRadius: 14))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14).enamel(.white)
        }
        .buttonStyle(Press()).disabled(sale != nil)
        .accessibilityIdentifier("guest.\(lane)")
        .accessibilityLabel(clue ? l("\(name) has a mystery order", "طلب غامض من \(name)") :
            l("\(name), \(treats), \(price) coins. \(status)", "\(name)، \(treats)، \(l.number(price)) عملة. \(status)"))
        .accessibilityHint(prompt)
    }

    private func plate(_ food: Treat) -> some View {
        let item = game.plates[food.id], known = game.known(food)
        let quantity = min(game.capacity - item.stock, game.quantity(food))
        let name = l(food.name)
        let status = !known ? l("Locked, \(food.cost) coins", "مقفل، \(l.number(food.cost)) عملة") :
            item.batch == nil ? l("\(item.stock) in stock", "المتاح \(l.number(item.stock))") :
            l("\(item.stock) in stock, preparing more", "المتاح \(l.number(item.stock))، يجري تحضير المزيد")
        let action = !known ? l("See recipe", "اعرض الوصفة") :
            quantity == 0 ? l("Plate full", "الطبق ممتلئ") :
            food.drink ? l("Pour \(quantity)", "حضّر \(l.number(quantity))") : l("Bake \(quantity)", "اخبز \(l.number(quantity))")
        return Button { desk.bake(food) } label: {
            VStack(spacing: 9) {
                ItemRow(art: food.art, title: name, subtitle: status)
                if let batch = item.batch {
                    if !desk.relaxed { TimingBar(batch: batch, language: l) }
                    Text(desk.relaxed ? l("Tap for a tip", "اضغط لمكافأة") : l("Tap at the star", "اضغط عند النجمة"))
                        .font(.headline)
                } else {
                    Text(action).font(.headline).foregroundStyle(Color.mintLeaf)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(14).enamel(desk.attention.contains(food) ? .butter : .white)
        }.buttonStyle(Press())
            .accessibilityIdentifier("tray.\(food.id)")
            .accessibilityLabel(name).accessibilityValue(status)
            .accessibilityHint(item.batch == nil ? action : l("Tap again to earn a tip", "اضغط مرة ثانية للمكافأة"))
    }

    private func section(_ text: String, id: String) -> some View {
        Text(text).font(.title2.weight(.black)).accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8).id(id)
    }

    private func tool(_ page: Page, _ icon: String, _ title: String, _ id: String) -> some View {
        WarmButton(title: title, art: icon, shade: .butter) { desk.open(page) }
            .accessibilityIdentifier(id)
    }

    private func jump(_ name: String, _ id: String, _ proxy: ScrollViewProxy) -> some View {
        Button(name) { scroll(id, proxy) }
    }

    private func scroll(_ id: String, _ proxy: ScrollViewProxy) {
        withAnimation(quiet ? nil : .easeOut(duration: 0.25)) { proxy.scrollTo(id, anchor: .top) }
    }
}

