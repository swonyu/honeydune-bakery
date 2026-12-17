import SwiftUI

struct DistrictPage: View {
    let desk: Counter
    @State private var selected: District
    @Environment(\.dynamicTypeSize) private var type
    private var l: Language { desk.l }

    init(desk: Counter, focus: District? = nil) {
        self.desk = desk
        let b = desk.game
        _selected = State(initialValue: focus ?? b.nextStop ?? b.district)
    }

    var body: some View {
        let b = desk.game
        let stack = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
        VStack(spacing: 13) {
            stack {
                IslandPhotoButton(desk:desk)
                if !type.isAccessibilitySize { Spacer(minLength: 1) }
                HStack(spacing: 5) {
                    Painting("coin", 21)
                    Text(l("\(l.number(b.passiveRate)) per minute", "\(l.number(b.passiveRate)) في الدقيقة"))
                }.accessibilityElement(children: .combine)
            }.font(.subheadline.weight(.bold))
            IslandMap(desk: desk, selected: $selected)
            HStack(spacing: 10) {
                Ornament(symbol: "chevron.backward", label: l("Previous shop", "الفرع السابق")) { step(-1) }
                    .accessibilityIdentifier("previous.stop")
                Spacer(minLength: 0)
                VStack(spacing: 1) {
                    Text(l(selected.name)).font(.title3.weight(.black))
                    Text(status).font(.subheadline.weight(.bold)).foregroundStyle(Color.mintLeaf)
                }
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine).accessibilityIdentifier("location")
                Spacer(minLength: 0)
                Ornament(symbol: "chevron.forward", label: l("Next shop", "الفرع التالي")) { step(1) }
                    .accessibilityIdentifier("next.stop")
            }
            LocationDetails(desk: desk, site: selected) { step(-1) }
                .id(selected)
        }
    }

    private var status: String {
        let b = desk.game
        if selected == b.district { return l("Serving here", "أنت هنا") }
        if selected.id < b.branches { return l("Open", "مفتوح") }
        if b.canOpen(selected) { return l("Ready to open", "جاهز للافتتاح") }
        if selected == b.nextStop { return l("Your next bakery", "مخبزك القادم") }
        return l("Locked", "مقفل")
    }

    private func step(_ direction: Int) {
        let sites = District.allCases
        selected = sites[(selected.id + direction + sites.count) % sites.count]
        desk.feedback(.tap)
    }
}

private struct IslandMap: View {
    let desk: Counter
    @Binding var selected: District
    @Environment(\.quietGame) private var quiet
    private var l: Language { desk.l }

    // The map never mirrors. Label positions follow the painted landmarks.
    private let labels: [CGPoint] = [
        .init(x: 0.292, y: 0.867), .init(x: 0.727, y: 0.693), .init(x: 0.236, y: 0.516),
        .init(x: 0.757, y: 0.356), .init(x: 0.357, y: 0.222)
    ]

    var body: some View {
        Image(decorative: "island").resizable().scaledToFit()
            .overlay {
                GeometryReader { proxy in
                    ForEach(District.allCases) { spot in
                        let point = labels[spot.id]
                        label(spot)
                            .frame(width: proxy.size.width * 0.42, height: 56, alignment: .bottom)
                            .position(x: proxy.size.width * point.x, y: proxy.size.height * point.y - 14)
                    }
                    if desk.game.crowned {
                        Button { desk.open(.harbor) } label: {
                            HStack(spacing: 4) {
                                Text(l("Dock", "المرسى")).font(.bun(15, .black))
                                    .foregroundStyle(Color.white)
                                Painting((desk.game.port.currentBoat ?? .lemon).art, 48)
                                    .shadow(color: Color.cocoa.opacity(0.27), radius: 1, y: 1)
                            }
                            .padding(.leading, 12).padding(.trailing, 5)
                            .frame(height: 37)
                            .enamel(.mintLeaf, radius: 18, depth: 2)
                            .frame(minHeight: 52).contentShape(.rect)
                        }
                        .buttonStyle(Press())
                        .accessibilityLabel(l("Nunu’s dock", "مرسى نونو"))
                        .accessibilityIdentifier("dock")
                        .position(x: proxy.size.width * 0.782, y: proxy.size.height * 0.883)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 21))
            .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(Color.crust, lineWidth: 2.5))
            .shadow(color: .cocoa.opacity(0.21), radius: 1, y: 3)
            .environment(\.layoutDirection, .leftToRight)
    }

    private func label(_ site: District) -> some View {
        let b = desk.game
        let active = selected == site
        let here = site == b.district
        let open = site.id < b.branches
        let ready = b.canOpen(site)
        let state = here ? l("Serving here", "أنت هنا") : open ? l("Open", "مفتوح") :
            ready ? l("Ready to open", "جاهز للافتتاح") : l("Locked", "مقفل")
        return Button {
            if site != selected { desk.feedback(.tap) }
            withAnimation(quiet ? nil : .spring(duration: 0.21, bounce: 0.15)) { selected = site }
        } label: {
            HStack(spacing: 3.5) {
                Image(systemName: here ? "mappin" : open ? "storefront.fill" : ready ? "plus" : "lock.fill")
                    .font(.system(size: 11, weight: .black))
                    .accessibilityHidden(true)
                Text(l(site.name)).font(.bun(active ? 14 : 12.5, .heavy))
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(here && !active ? Color.white : .cocoa)
            .padding(.horizontal, 11).padding(.vertical, 8)
            .background {
                RoundedRectangle(cornerRadius: 15).fill(active ? Color.honey : here ? .mintLeaf : .vanilla)
                    .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.crust, lineWidth: 2))
                    .shadow(color: .cocoa.opacity(0.44), radius: 1, y: 2)
            }
            .overlay(alignment: .top) {
                if active {
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.system(size: 15, weight: .black)).foregroundStyle(Color.white)
                        .shadow(color: .cocoa, radius: 1, y: 2).offset(y: -16)
                        .accessibilityHidden(true)
                }
            }
            .environment(\.layoutDirection, l == .ar ? .rightToLeft : .leftToRight)
            .frame(minHeight: 44, alignment: .bottom)
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityLabel(l(site.name)).accessibilityValue(state)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityHint(l("Show bakery details", "اعرض تفاصيل المخبز"))
        .accessibilityIdentifier("pin.\(site.id)")
    }
}

private struct LocationDetails: View {
    let desk: Counter
    let site: District
    let findPrevious: () -> Void
    private var l: Language { desk.l }
    private var b: Bakery { desk.game }

    var body: some View {
        VStack(spacing: 11) {
            ItemRow(art: site.specialty.art, title: l(site.specialty.name), subtitle: l(site.custom))
            if b.district == site { activeStore }
            else if b.branches > site.id { visit }
            else if site == b.nextStop { opening }
            else if let previous = District(rawValue: site.id - 1) {
                Button(action: findPrevious) {
                    HStack(spacing: 9) {
                        Painting(previous.specialty.art, 35)
                        Text(l("Open \(l(previous.name)) first", "افتح \(l(previous.name)) أولًا"))
                            .font(.headline).multilineTextAlignment(.center)
                        Image(systemName: "chevron.forward").font(.subheadline.bold())
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(.rect)
                }
                .buttonStyle(Press())
                .accessibilityIdentifier("map.prerequisite")
                .accessibilityHint(l("Find that shop on the map", "اعرض موقع الفرع على الخريطة"))
            }
            if site.id < b.branches {
                Button { desk.open(.front(site, .shop)) } label: {
                    HStack(spacing: 9) {
                        Painting("shop", 40)
                        Text(l("Storefront", "الواجهة")).font(.headline.weight(.bold))
                        Spacer(minLength: 0)
                        ShopStarsView(count: b.stars(at: site).count, l: l, size: 19)
                        Image(systemName: "chevron.forward").font(.subheadline.weight(.bold))
                    }.frame(minHeight: 55)
                }.buttonStyle(Press()).accessibilityIdentifier("front.map")
            }
        }
    }

    @ViewBuilder private var opening: some View {
        let origin = District.allCases[site.id - 1]
        let orders = b.localServed[origin.id]
        let enough = orders >= site.visits
        VStack(alignment: .leading, spacing: 7) {
            Label(l("\(l(origin.name)) · \(min(orders, site.visits)) of \(site.visits) served",
                    "\(l(origin.name)) · خدمت \(l.number(min(orders, site.visits))) من \(l.number(site.visits))"),
                  systemImage: enough ? "checkmark.circle.fill" : "person.2.fill")
                .font(.subheadline.weight(.heavy)).foregroundStyle(enough ? Color.mintLeaf : .cocoa)
            ProgressView(value: Double(min(orders, site.visits)), total: Double(site.visits))
                .tint(.mintLeaf).accessibilityHidden(true)
            if b.unlocked < 6, let treat = Treat(rawValue: b.unlocked) {
                Button { desk.open(.recipe(treat)) } label: {
                    HStack {
                        Painting(treat.art, 36)
                        Text(l("Learn \(l(treat.name).lowercased())", "تعلّم وصفة \(l(treat.name))"))
                        Spacer()
                        CoinLabel(value: treat.cost, language: l, size: 16)
                        Image(systemName: "chevron.forward").font(.subheadline)
                    }.frame(minHeight: 46)
                }
                .font(.headline).buttonStyle(Press())
                .accessibilityIdentifier("map.recipe")
            }
        }
        if !enough && b.district != origin {
            WarmButton(title: l("Go to \(l(origin.name))", "انتقل إلى \(l(origin.name))"), shade: .butter) { desk.travel(origin) }
                .accessibilityIdentifier("back.origin")
        }
        WarmButton(title: l("Open for \(l.number(site.price))", "افتح مقابل \(l.number(site.price))"), art: "coin") {
            desk.travel(site)
        }
        .disabled(!b.canOpen(site))
        .accessibilityIdentifier("open.\(site.id)")
        if b.coins < site.price {
            let left = site.price - b.coins
            Text(l("\(l.number(left)) \(left == 1 ? "coin" : "coins") to go", "متبقّي \(l.number(site.price - b.coins)) عملة"))
                .font(.subheadline.weight(.medium))
        }
    }

    @ViewBuilder private var visit: some View {
        if let pending = b.waiting?[site.id]?.first(where: \.isRiddle) {
            let name = l(pending.guest.name)
            Label(l("\(name) has a mystery order here", "طلب غامض من \(name) في هذا الفرع"), systemImage: "envelope.fill")
                .font(.subheadline.weight(.bold))
        }
        if b.canPack(at: site) { Label(l("Gift box ready to pack", "علبة هدية بانتظارك"), systemImage: "gift.fill").font(.subheadline.weight(.bold)) }
        WarmButton(title: l("Visit \(l(site.name))", "زر \(l(site.name))"), shade: .mintLeaf) { desk.travel(site) }
            .accessibilityIdentifier("visit.\(site.id)")
    }

    @ViewBuilder private var activeStore: some View {
        if site == .palace {
            if b.crowned {
                Label(l("Royal picnic hosted", "أقمت النزهة الملكية"), systemImage: "crown.fill").font(.headline)
            } else if b.feastReady {
                WarmButton(title: l("Host the picnic", "جهّز النزهة"), art: "basket") { desk.open(.feast) }
                    .accessibilityIdentifier("map.picnic")
            } else {
                Text(l("Royal picnic · \(b.localServed[site.id])/24 guests here",
                       "النزهة الملكية · ضيوف هذا الفرع \(l.number(b.localServed[site.id])) من ٢٤"))
            }
        }
        if b.unlocked == 6 {
            let box = b.pendingBox(at: site)
            if let pending = b.box {
                WarmButton(title: l("Pack a gift box", "جهّز علبة هدية"), art: "parcel", shade: .honey) {
                    desk.open(.packing(pending))
                }.accessibilityIdentifier("map.box")
            } else if box.number < 3 {
                Text(l("Next gift box at \(box.requiredSales) orders here. You’ve served \(b.localServed[site.id]).",
                       "العلبة التالية بعد \(l.number(box.requiredSales)) طلبًا هنا. قدّمت \(l.number(b.localServed[site.id])) حتى الآن."))
                    .font(.subheadline)
            } else {
                Text(l("Route complete · +2 coins/min. A new order arrives tomorrow.", "اكتمل المسار · عملتان إضافيتان في الدقيقة. علبة جديدة غدًا."))
                    .font(.subheadline)
            }
        }
        WarmButton(title: l("Back to the counter", "العودة للمخبز"), shade: .butter) { desk.dismissPage() }
    }
}

