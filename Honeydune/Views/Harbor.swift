import SwiftUI

struct DockButton: View {
    let desk: Counter
    var body: some View {
        let boat = desk.game.port.currentBoat
        let l = desk.l
        WarmButton(title: boat == nil ? l("Sail with Nunu", "أبحر مع نونو") : l("Nunu’s dock", "مرسى نونو"),
                   art: (boat ?? .lemon).art) {
            desk.open(.harbor)
        }.accessibilityIdentifier("visit.dock")
    }
}

struct HarborPage: View {
    let desk: Counter
    @State private var buying: Vessel?
    @Environment(\.dynamicTypeSize) private var type
    private var l: Language { desk.l }
    private var port: Harbor { desk.game.port }

    var body: some View {
        let boat = port.nextBoat ?? port.currentBoat ?? .lemon
        VStack(spacing: 15) {
            BoatAtAnchor(vessel: boat, necklace: port.necklace, l: l)
            if port.fleet > 0 { totals }
            if let offer = port.nextBoat {
                shipyard(offer)
            } else if let trip = port.nextTrip {
                let resume = port.drafts[trip.id] != nil
                Text(l(trip.title)).font(.title2.weight(.black)).multilineTextAlignment(.center)
                WarmButton(title: resume ? l("Continue voyage \(trip.number)", "أكمل الرحلة \(l.number(trip.number))") :
                            l("Chart voyage \(trip.number)", "ارسم مسار الرحلة \(l.number(trip.number))"), art: "compass") {
                    desk.open(.voyage(trip))
                }.accessibilityIdentifier("voyage.next")
            } else if port.seenFountain {
                WarmButton(title: l("Visit the fountain", "زيارة النافورة"), art: "bottle") { desk.open(.fountain) }
                    .accessibilityIdentifier("dock.photo")
            }
        }
        .alert(l("Launch \(buying.map { l($0.name) } ?? "")?", "نطلق مركب \(buying.map { l($0.name) } ?? "")؟"), isPresented: Binding(
            get: { buying != nil }, set: { if !$0 { buying = nil } }
        ), presenting: buying) { boat in
            Button(l("Spend \(l.number(boat.price)) coins", "ادفع \(l.number(boat.price)) عملة")) {
                guard desk.game.launch(boat, now: Counter.now), let trip = desk.game.port.nextTrip else { return }
                desk.feedback(.buy)
                desk.save()
                desk.page = .voyage(trip)
            }
            Button(l("Cancel", "إلغاء"), role: .cancel) {}
        } message: { boat in
            let left = l.number(max(0, desk.game.coins - boat.price))
            Text(l("Opens five new voyages. You’ll have \(left) coins left.", "يفتح خمس رحلات جديدة. يبقى في رصيدك \(left) عملة."))
        }
        if port.finished > 0 { logbook }
    }

    private var totals: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 15))
        return layout {
            HStack(spacing: 4) {
                Painting("compass", 28)
                Text(l("\(port.finished) of 15", "\(l.number(port.finished)) من ١٥"))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(l("\(port.finished) of 15 voyages", "رحلات مكتملة \(l.number(port.finished)) من ١٥"))
            if !type.isAccessibilitySize { Spacer(minLength: 0) }
            HStack(spacing: 4) {
                Painting("pearl", 29)
                Text(l("\(port.pearls) of 15", "\(l.number(port.pearls)) من ١٥"))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(l("\(port.pearls) of 15 pearls", "لآلئ \(l.number(port.pearls)) من ١٥"))
            if !type.isAccessibilitySize { Spacer(minLength: 0) }
            HStack(spacing: 4) {
                Painting("coin", 23)
                Text(l("+\(port.income)/min", "+\(l.number(port.income))/د"))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(l("\(port.income) coins per minute from voyages", "دخل رحلات البحر \(l.number(port.income)) عملة في الدقيقة"))
        }
        .font(.subheadline.weight(.heavy)).monospacedDigit()
    }

    @ViewBuilder private func shipyard(_ offer: Vessel) -> some View {
        let balance = desk.game.coins
        Text(l(offer.name))
            .font(.title2.weight(.black)).multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
        Text(l(offer.pitch))
            .font(.body.weight(.medium))
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        WarmButton(title: l("Launch for \(l.number(offer.price))", "أطلق المركب بـ\(l.number(offer.price))"), art: "coin") {
            buying = offer
        }
        .accessibilityLabel(l("Launch for \(l.number(offer.price)) coins", "أطلق المركب بـ\(l.number(offer.price)) عملة"))
        .accessibilityIdentifier("boat.launch")
        .disabled(balance < offer.price)
        if balance < offer.price {
            let amount = l.number(offer.price - balance)
            Text(l("Earn \(amount) more coins at the bakery.", "باقي \(amount) عملة من المخبز."))
                .font(.subheadline.weight(.bold)).foregroundStyle(Color.caramel).multilineTextAlignment(.center)
            WarmButton(title: l("Back to the bakery", "العودة للمخبز"), shade: .butter) { desk.dismissPage() }
                .accessibilityIdentifier("dock.bake")
        }
        HStack(spacing: 12) {
            Painting("compass", 39)
            Text(l("Plan five deliveries across the bay. Each new route earns one more coin per minute.",
                   "خطّط لخمس رحلات توصيل عبر الخليج. كل مسار جديد يزيد دخلك عملة في الدقيقة."))
                .font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var logbook: some View {
        VStack(spacing: 12) {
            Perforation()
            HStack {
                Text(l("Nunu’s logbook", "سجلّ نونو")).font(.title3.weight(.black))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Painting("bottle", 38)
            }
            if !port.necklace {
                Text(l("Take the long way for a pearl. Find all 15 to dress up your boat.",
                       "جرّب الدروب الأطول لجمع اللؤلؤ. اجمع اللآلئ الخمس عشرة لتزيّن مركبك."))
                    .font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Voyage.allCases.prefix(port.finished).reversed()) { trip in
                Button { desk.open(.log(trip)) } label: {
                    HStack(spacing: 11) {
                        Text(l.number(trip.number))
                            .font(.bun(18, .black))
                            .frame(width: 34, height: 34)
                            .background(Color.butter, in: .circle)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(l(trip.title)).font(.headline.weight(.heavy))
                            if port.drafts[trip.id] != nil {
                                Text(l("Chart in progress", "مسار غير مكتمل")).font(.subheadline).foregroundStyle(Color.mintLeaf)
                            } else if !port.foundPearl(trip) {
                                Text(l("Pearl still hidden · \(trip.bonus) coins", "اللؤلؤة بانتظارك · \(l.number(trip.bonus)) عملة"))
                                    .font(.subheadline).foregroundStyle(Color.caramel)
                            }
                        }
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if port.foundPearl(trip) { Painting("pearl", 37) }
                        Image(systemName: "chevron.forward").font(.headline)
                    }
                    .frame(minHeight: 48)
                }
                .accessibilityValue(port.foundPearl(trip) ? l("Pearl found", "جمعت اللؤلؤة") : "")
                .buttonStyle(Press())
                .accessibilityIdentifier("log.\(trip.id)")
                if trip.id != 0 { Divider() }
            }
        }
    }
}

