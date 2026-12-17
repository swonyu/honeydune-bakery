import SwiftUI

struct FrontEditor: View {
    let desk: Counter
    let site: District
    @State private var selected: FrontSelection = .left
    @State private var preview: OutdoorItem?
    @State private var visitor: Regular?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.quietGame) private var quiet
    private var l: Language { desk.l }
    private var b: Bakery { desk.game }
    private var layout: Storefront { b.shopfront(site) }
    private var art: FrontPhoto {
        var result = FrontPhoto(game: b, site: site, l: l)
        if let preview, let side = selected.side { result.layout[side] = preview }
        if let visitor, selected == .friend { result.layout.friend = visitor }
        return result
    }

    var body: some View {
        VStack(spacing: 15) {
            FrontScene(photo: art, selection: selected, select: choose, swap: move)
                .frame(maxWidth: type.isAccessibilitySize ? 262 : 337)
                .animation(quiet ? nil : .easeOut(duration: 0.18), value: art.layout)
            selector
            if selected == .friend { friends } else { objects }
            WarmButton(title: l("Done decorating", "انتهيت من التزيين")) {
                desk.open(.front(site, .shop))
            }.accessibilityIdentifier("front.done")
        }
    }

    private var selector: some View {
        let design = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 7))
        return design {
            ForEach(FrontSelection.allCases) { slot in
                let on = selected == slot
                Button { choose(slot) } label: {
                    Text(l(slot.label)).font(.headline.weight(.heavy))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(on ? Color.white : .cocoa)
                        .enamel(on ? .mintLeaf : .vanilla, radius: 14, depth: 2)
                }
                .buttonStyle(Press())
                .accessibilityIdentifier("spot.\(slot.id)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }.environment(\.layoutDirection, .leftToRight)
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 9), count: type.isAccessibilitySize ? 3 : 5)
    }

    @ViewBuilder private var objects: some View {
        let side = selected.side ?? .left
        let current = layout[side]
        let active = preview ?? current
        if let preview, let price = preview.price {
            WarmButton(title: l("Buy \(l(preview.title).lowercased()) · \(l.number(price))",
                                "اشتر \(l(preview.title)) · \(l.number(price))"), art: "coin") {
                place(preview, side, purchase: true)
            }
            .disabled(b.coins < price)
            .accessibilityIdentifier("place.buy")
            Text(price > b.coins ?
                l("Preview only. Earn \(l.number(price - b.coins)) more \(price - b.coins == 1 ? "coin" : "coins") to keep it.", "معاينة فقط. تحتاج \(l.number(price - b.coins)) عملة إضافية للشراء.") :
                l("Buy once to use at all five bakeries.", "اشترها مرة واحدة وزيّن بها كل فروعك."))
                .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
        } else if let preview, let site = preview.origin {
            Text(l("Preview · \(l(preview.title))", "معاينة · \(l(preview.title))")).font(.headline.weight(.heavy))
            Text(l("Earn three stars at \(l(site.name)) to keep this piece.", "اجمع ثلاث نجوم في \(l(site.name)) لتحصل على هذه الزينة."))
                .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
        } else {
            HStack(spacing: 9) {
                Text(active.map { l($0.title) } ?? l("Empty spot", "مكان فارغ"))
                    .font(.headline.weight(.heavy))
                Spacer(minLength: 0)
                Button { place(nil, side) } label: {
                    Text(l("Remove", "إزالة")).font(.subheadline.weight(.bold)).foregroundStyle(Color.mintLeaf)
                        .frame(minWidth: 48, minHeight: 44)
                }.buttonStyle(Press()).disabled(current == nil)
                    .accessibilityIdentifier("place.remove")
            }
        }
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(OutdoorItem.allCases) { item in
                let status: String = b.owns(item) ? l("In your collection", "في مجموعتك") :
                    item.origin.map { l("Three stars at \(l($0.name))", "ثلاث نجوم في \(l($0.name))") } ??
                    l("Preview. Costs \(item.price ?? 0) coins to keep", "معاينة بسعر \(l.number(item.price ?? 0)) عملة")
                let badge: String? = b.owns(item) ? nil : item.origin == nil ? "coin" : "star"
                Button {
                    if b.owns(item) { place(item, side) }
                    else {
                        preview = preview == item ? nil : item
                        desk.feedback(.tap)
                    }
                } label: {
                    tile(item.art, selected: item == active, badge: badge)
                }
                .buttonStyle(Press())
                .accessibilityLabel(l(item.title))
                .accessibilityValue(status)
                .accessibilityAddTraits(active == item ? .isSelected : [])
                .accessibilityIdentifier("outdoor.\(item.id)")
            }
        }
        Button(action: move) {
            Label(l("Swap sides", "بدّل الجانبين"), systemImage: "arrow.left.arrow.right")
                .font(.headline.weight(.bold)).foregroundStyle(Color.mintLeaf)
                .frame(maxWidth: .infinity, minHeight: 44)
        }.buttonStyle(Press()).accessibilityIdentifier("front.swap")
        Text(l("Tap a spot, then pick a piece. Drag across the storefront to swap sides.",
              "حدّد مكانًا واختر زينة. اسحب من طرف الواجهة إلى الطرف الآخر لتبدّل بين الجانبين."))
            .font(.footnote.weight(.medium)).multilineTextAlignment(.center)
    }

    @ViewBuilder private var friends: some View {
        let guest = visitor ?? layout.friend
        if let guest, b.album.cookie(for: guest) == nil {
            Text(l("Preview · \(l(guest.name))", "معاينة · \(l(guest.name))")).font(.headline.weight(.heavy))
            if b.letters.contains(guest) {
                WarmButton(title: l("Make \(l(guest.name)) a cookie", "زيّن بسكويتة لـ\(l(guest.name))"), art: "biscuit") {
                    desk.open(.piping(guest))
                }.accessibilityIdentifier("friend.cookie")
            } else {
                Text(l("Collect \(l(guest.name))’s letter, then give them a cookie to invite them.",
                       "احصل على رسالة \(l(guest.name)) ثم أهدِه بسكويتة لتدعوه."))
                    .multilineTextAlignment(.center).font(.subheadline.weight(.semibold))
            }
        } else if let guest {
            HStack {
                if let cookie = b.album.cookie(for: guest) {
                    CookieArt(cookie: cookie).frame(width: 51, height: 51)
                }
                Text(l("\(l(guest.name)) tips 5 extra coins per visit here.", "يدفع \(l(guest.name)) ٥ عملات إضافية في كل زيارة لهذا الفرع."))
                    .font(.subheadline.weight(.bold))
            }
        } else {
            Text(l("After a cookie gift, invite that friend to your shopfront. They’ll tip 5 extra coins when you serve them here.",
                   "بعد إهداء بسكويتة، ادعُ صاحبها إلى واجهة المخبز. ستحصل على ٥ عملات إضافية عند تقديم طلبه في هذا الفرع."))
                .multilineTextAlignment(.center).font(.subheadline.weight(.semibold))
        }
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Regular.allCases) { person in
                let unlocked = b.album.cookie(for: person) != nil
                Button {
                    if unlocked { invite(person) }
                    else {
                        visitor = visitor == person ? nil : person
                        desk.feedback(.tap)
                    }
                } label: {
                    tile(person.happy, selected: guest == person, badge: unlocked ? nil : "lock")
                }
                .buttonStyle(Press())
                .accessibilityLabel(l(person.name))
                .accessibilityValue(unlocked ? l("Can invite", "متاح للدعوة") : l("Needs a cookie gift", "يحتاج هدية بسكويت"))
                .accessibilityAddTraits(guest == person ? .isSelected : [])
                .accessibilityIdentifier("friend.\(person.id)")
            }
        }
        Button { invite(nil) } label: {
            Text(l("No friend in the photo", "التقط الصورة بدون صديق")).font(.headline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Color.mintLeaf)
        }.buttonStyle(Press()).accessibilityIdentifier("friend.remove")
    }

    private func tile(_ art: String, selected: Bool, badge: String?) -> some View {
        Color.white.opacity(0.82)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Painting(art).padding(6)
            }
            .clipShape(.rect(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(selected ? Color.mintLeaf : .butter, lineWidth: selected ? 3 : 1.5))
            .overlay(alignment: .bottomTrailing) {
                if let badge {
                    Painting(badge, 20).padding(1).background(Color.vanilla, in: .circle).offset(x: 2, y: 2)
                } else if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .symbolRenderingMode(.palette).foregroundStyle(.white, Color.mintLeaf)
                        .font(.system(size: 20, weight: .heavy)).offset(x: 2, y: 2)
                }
            }
    }

    private func choose(_ spot: FrontSelection) {
        selected = spot
        preview = nil
        visitor = nil
        desk.feedback(.tap)
    }

    private func place(_ item: OutdoorItem?, _ side: FrontSide, purchase: Bool = false) {
        guard desk.game.decorate(site, side: side, with: item, buying: purchase) else { return }
        preview = nil
        desk.save()
        desk.feedback(purchase ? .buy : .flip)
    }

    private func invite(_ guest: Regular?) {
        guard desk.game.invite(guest, to: site) else { return }
        visitor = nil
        desk.save()
        desk.feedback(guest == nil ? .flip : .reward)
    }

    private func move() {
        let previous = layout
        guard desk.game.decorate(site, side: .left, with: previous.right),
              desk.game.decorate(site, side: .right, with: previous.left) else { return }
        preview = nil
        visitor = nil
        if selected != .friend { selected = selected == .left ? .right : .left }
        desk.save()
        desk.feedback(.flip)
    }
}

