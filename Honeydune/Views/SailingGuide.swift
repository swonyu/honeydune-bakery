import SwiftUI

struct SailingGuide: View {
    let trip: Voyage
    let boat: Vessel
    let l: Language
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Painting("lifebuoy", 39)
                Text(l("How to sail", "طريقة الإبحار")).font(.title2.weight(.black))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .padding(.horizontal, 21).padding(.vertical, 16)
            .background(Color.butter)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ItemRow(art: boat.art, title: l("Start at the boat", "ابدأ من المركب"),
                            subtitle: l("Tap a neighboring square or drag from Nunu. Move up, down, left or right. Go around the rocks.",
                                        "اضغط على خانة مجاورة أو اسحب من عند نونو. تحرّك فوق أو تحت، يمين أو يسار. لفّ حول الصخور."))
                    Perforation()
                    Text(l("Pick up each treat before you visit its guest.", "خذ كل صنف قبل ما تمرّ على صاحبه."))
                        .font(.headline.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                    ForEach(trip.deliveries, id: \.guest) { stop in
                        delivery(stop)
                    }
                    if trip.deliveries.count > 1 {
                        Text(l("You can carry several orders at once.", "تقدر تشيل أكثر من طلب بنفس الوقت.")).font(.subheadline)
                    }
                    Perforation()
                    ItemRow(art: "jetty", title: l("End at the flag", "اختم عند العلم"),
                            subtitle: l("Don’t cross your own trail. Tap an earlier dot to go back. After the last delivery, head to the flag.",
                                        "لا تمرّ على نفس الخانة مرّتين. اضغط على نقطة في مسارك عشان ترجع لها. بعد آخر توصيلة، اتّجه للعلم."))
                    ItemRow(art: "pearl", title: l("An optional detour", "درب إضافي لو تحبّ"),
                            subtitle: l("Sail through the shell for \(trip.bonus) extra coins. Each pearl pays once. You can come back for it later.",
                                        "مرّ على خانة اللؤلؤة عشان تكسب \(l.number(trip.bonus)) عملة إضافية. لكل لؤلؤة مكافأة وحدة، وتقدر ترجع لها بعدين."))
                    ItemRow(art: "compass", title: l("Free hints", "تلميحات مجانية"),
                            subtitle: l("A hint takes one step for you. It may back up to get out of a dead end. Undo restores your route.",
                                        "التلميح يقدّمك خطوة. لو انسدّ الطريق يرجّعك للمفترق. اضغط تراجع عشان تستعيد مسارك."))
                }
                .padding(21).frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            WarmButton(title: l("Back to my chart", "العودة لمساري")) { dismiss() }
                .accessibilityIdentifier("rules.done")
                .padding(.horizontal, 18).padding(.top, 9).padding(.bottom, 17)
        }
        .fontDesign(.rounded)
        .foregroundStyle(Color.cocoa)
        .background(Color.vanilla.ignoresSafeArea())
    }

    private func delivery(_ stop: Voyage.Delivery) -> some View {
        let food = l(stop.food.name)
        let name = l(stop.customer.name)
        let stack = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 11))
        return stack {
            HStack(spacing: 9) {
                Painting(stop.food.art, 51)
                Image(systemName: "arrow.forward").font(.headline.weight(.heavy)).foregroundStyle(Color.mintLeaf)
                Painting(stop.customer.art, 51)
            }
            Text(l("\(food) for \(name)", "\(food) لـ\(name)"))
                .font(.body.weight(.bold)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: type.isAccessibilitySize ? .center : .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l("\(food) for \(name)", "\(food) لـ\(name)"))
    }
}
