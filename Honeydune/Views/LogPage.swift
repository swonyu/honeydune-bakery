import SwiftUI

struct LogPage: View {
    let desk: Counter
    let trip: Voyage
    var receipt: VoyageReceipt?
    private var port: Harbor { desk.game.port }
    private var l: Language { desk.l }

    var body: some View {
        let best = port.completed[trip.id]
        let during = port.drafts[trip.id] != nil
        VStack(spacing: 16) {
            if let receipt {
                HStack(spacing: 6) {
                    ForEach(trip.deliveries, id: \.guest) { stop in
                        Painting(stop.customer.happy, trip.deliveries.count == 1 ? 124 : 87)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(trip.deliveries.map { l($0.customer.name) }.joined(separator: l(", ", "، ")))
                title
                if receipt.payout > 0 {
                    HStack {
                        if receipt.newPearl { Painting("pearl", 35) }
                        CoinLabel(value: receipt.payout, language: l, size: 26)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(l("Earned \(receipt.payout) coins", "كسبت \(l.number(receipt.payout)) عملة"))
                    .accessibilityIdentifier("sea.earnings")
                    BonusTicket(desk: desk, source: .voyage(receipt))
                }
                if receipt.first {
                    Text(l("New route · +1 coin per minute", "مسار جديد · +١ عملة في الدقيقة"))
                        .font(.subheadline.weight(.heavy)).foregroundStyle(Color.mintLeaf)
                } else if receipt.betterChart {
                    Image(systemName: "flag.checkered.2.crossed").font(.title2)
                    Text(l("Best yet · \(receipt.path.count - 1) moves",
                           "أفضل مسار لك · \(l.number(receipt.path.count - 1)) خطوة"))
                        .font(.headline.weight(.heavy)).foregroundStyle(Color.mintLeaf)
                }
                if receipt.necklace {
                    PearlString().frame(width: 155, height: 35)
                    Text(l("15 pearls! Look for them on the bow of your boat.", "١٥ لؤلؤة! شوفها على مقدّمة مركبك."))
                        .font(.headline.weight(.heavy))
                } else if receipt.newPearl {
                    Text(l("Pearl found · \(port.pearls) of 15", "جمعت لؤلؤة · \(l.number(port.pearls)) من ١٥"))
                        .font(.subheadline.weight(.semibold))
                }
            } else if let best {
                let route = ChartTrace(trip, draft: best)
                Lagoon(trace: route, boat: trip.vessel)
                    .frame(maxWidth: 239)
                    .accessibilityHidden(false)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(l("Your best chart", "أفضل مسار لك"))
                title
                HStack {
                    if port.foundPearl(trip) { Painting("pearl", 33) }
                    Text(port.foundPearl(trip)
                         ? l("Best with a pearl · \(best.count - 1) moves", "أفضل مسار مع اللؤلؤة · \(l.number(best.count - 1)) خطوة")
                         : l("Best route · \(best.count - 1) moves", "أفضل مسار · \(l.number(best.count - 1)) خطوة"))
                        .font(.headline.weight(.heavy))
                }
            }
            VStack(spacing: 13) {
                Perforation()
                Text(l(trip.log))
                    .font(.system(.body, design: .serif, weight: .medium))
                    .lineSpacing(4).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack {
                    Painting("bottle", 33)
                    Spacer()
                    Text(l("Captain Nunu", "القبطان نونو")).font(.headline.weight(.heavy))
                }
            }.padding(.horizontal, 5)
            if trip == .fountain {
                WarmButton(title: l("See Inky’s painting", "شاهد لوحة حبر"), art: "envelope") {
                    desk.open(.fountain)
                }.accessibilityIdentifier("see.fountain")
            } else if receipt?.first == true, let next = port.nextTrip {
                WarmButton(title: l("Voyage \(next.number) · \(l(next.title))",
                                    "الرحلة \(l.number(next.number)) · \(l(next.title))"), art: "compass") {
                    desk.open(.voyage(next))
                }.accessibilityIdentifier("next.trip")
            } else if receipt != nil {
                WarmButton(title: port.nextBoat != nil ? l("See the new boat", "شاهد المركب الجديد") : l("Back to the dock", "العودة للمرسى"),
                           art: (port.nextBoat ?? port.currentBoat ?? .lemon).art) {
                    desk.open(.harbor)
                }.accessibilityIdentifier("return.dock")
            }
            let missing = !port.foundPearl(trip)
            let replay = missing ? l("Find the pearl · +\(trip.bonus) coins", "ابحث عن اللؤلؤة · +\(l.number(trip.bonus)) عملة") :
                l("Replay voyage", "أعد الرحلة")
            WarmButton(title: during ? l("Continue my chart", "أكمل مساري") : replay, art: missing ? "pearl" : "compass",
                       shade: receipt == nil && trip != .fountain ? .mintLeaf : .butter) {
                desk.open(.voyage(trip))
            }.accessibilityIdentifier("again.trip")
        }
        .multilineTextAlignment(.center)
    }

    private var title: some View {
        Text(l(trip.title))
            .font(.title2.weight(.black))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("log.title")
    }
}
