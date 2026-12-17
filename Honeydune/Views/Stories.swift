import SwiftUI

struct CluePage: View {
    let desk: Counter
    let lane: Int
    @State private var guessed: Set<Treat> = []
    var body: some View {
        let order = desk.game.orders[lane], l = desk.l
        Painting(order.guest.art, 134)
        Text(l(order.guest.name)).font(.title2.weight(.black))
        Text(l(order.guest.clue))
            .font(.title3.weight(.semibold))
            .multilineTextAlignment(.center).padding(18)
            .enamel(.white, radius: 19)
        Text(guessed.isEmpty ? l("What would you serve?", "ماذا ستقدّم؟") : l("One more guess. There’s no rush.", "جرّب مرة أخرى، خذ وقتك."))
            .font(.headline)
        ForEach(order.choices) { food in
            Button {
                if desk.game.solve(order, with: food) {
                    desk.feedback(.reward)
                    desk.save()
                    desk.page = nil
                    if !desk.prepareIfNeeded(order, now: Counter.now) { desk.say(l("You got it! Serve \(l(order.guest.name))", "أحسنت! قدّم الطلب إلى \(l(order.guest.name))"), food.art) }
                } else {
                    guessed.insert(food)
                    desk.feedback(.tap)
                }
            } label: {
                HStack(spacing: 12) {
                    Painting(food.art, 47)
                    Text(l(food.name)).font(.headline)
                    Spacer()
                    if guessed.contains(food) { Image(systemName: "xmark") }
                }
                .padding(.horizontal, 17).padding(.vertical, 8)
                .enamel(guessed.contains(food) ? .vanilla : .butter)
            }
            .buttonStyle(Press()).disabled(guessed.contains(food))
            .accessibilityIdentifier("choice.\(food.id)")
        }
    }
}

struct JournalPage: View {
    let desk: Counter
    @State private var tab: Int
    @Environment(\.dynamicTypeSize) private var type

    init(desk: Counter, startTab: Int) {
        self.desk = desk
        _tab = State(initialValue:startTab)
    }

    var body: some View {
        let b = desk.game, l = desk.l
        SegmentBar(titles: [l("Regulars","الزبائن"),l("Recipes","الوصفات"),l("Milestones","الإنجازات")], selected: $tab)
        if tab == 0 {
            Text(l("Solve a regular’s clue and serve their favorite to earn a letter and a permanent 3-coin tip.", "حلّ تلميح الزبون وقدّم طلبه المفضّل لتحصل على رسالة و٣ عملات إضافية مع كل طلب له."))
                .font(.subheadline).multilineTextAlignment(.center)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 250 : 139), spacing: 12)], spacing: 14) {
                ForEach(Regular.allCases) { guest in
                    let visited = b.visits[guest.id] != 0
                    let letter = b.letters.contains(guest)
                    Button { desk.open(.letter(guest)) } label: {
                        VStack(spacing: 6) {
                            if letter {
                                PortraitStamp(guest:guest, size:84)
                                    .padding(.vertical, 3)
                                    .overlay(alignment:.bottomTrailing) {
                                        LetterTreasure(friend:guest)
                                            .frame(width: 58,height:44)
                                            .shadow(color: .cocoa.opacity(0.21),radius:1,y:1)
                                            .offset(x:21,y:5)
                                    }
                            } else {
                                Painting(guest.art, 98).opacity(visited ? 1 : 0.38)
                            }
                            Text(visited ? l(guest.name) : l("A new face","وجه جديد")).font(.headline)
                            Text(letter ? l("Read letter","اقرأ الرسالة") : !visited ? meeting(guest) : l("Orders · \(b.visits[guest.id])", "الطلبات · \(l.number(b.visits[guest.id]))"))
                                .font(.subheadline).foregroundStyle(letter ? Color.mintLeaf : .cocoa)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(letter ? Color.lagoon.opacity(0.42) : .butter.opacity(0.45), in: .rect(cornerRadius: 21))
                        .overlay(alignment: .topTrailing) {
                            if b.unread.contains(guest) { Circle().fill(Color.cherry).frame(width: 12, height: 12).padding(10) }
                        }
                    }
                    .disabled(!visited).buttonStyle(Press())
                    .accessibilityValue(b.unread.contains(guest) ? l("New letter", "رسالة جديدة") : "")
                    .accessibilityIdentifier("regular.\(guest.id)")
                }
            }
        } else if tab == 1 {
            ForEach(Treat.allCases) { treat in
                let district = District.allCases.first { $0.specialty == treat }
                let source = district.map { l($0.name) } ?? l("Every bakery", "كل المخابز")
                let text = l("\(source) · \(treat.price) base coins", "\(source) · السعر الأساسي \(l.number(treat.price))")
                Button { desk.open(.recipe(treat)) } label: {
                    HStack {
                        ItemRow(art: treat.art, title: l(treat.name), subtitle: text)
                        if !b.known(treat) { Painting("lock", 28) }
                        Image(systemName:"chevron.forward").font(.callout.weight(.bold))
                            .foregroundStyle(Color.caramel)
                    }
                    .frame(maxWidth:.infinity, minHeight:58)
                    .contentShape(.rect)
                }
                .buttonStyle(Press())
                .accessibilityLabel(l(treat.name) + " · " + text)
                .accessibilityValue(b.known(treat) ? "" : l("Locked", "مقفلة"))
                .accessibilityHint(l("Open recipe card", "افتح بطاقة الوصفة"))
                .accessibilityIdentifier("recipe.row.\(treat.id)")
                Divider()
            }
        } else {
            milestone("shop", l("Bakeries","المخابز"), b.branches, 5)
            milestone("star", l("Shop stars", "نجوم الفروع"), b.starTotal, 15)
            milestone("envelope", l("Letters","الرسائل"), b.letters.count, 9)
            milestone("biscuit", l("Cookie gifts","هدايا البسكويت"), b.album.gifts, 9)
            milestone("parcel", l("Delivery routes","مسارات التوصيل"), b.completedRoutes, 5)
            milestone("basket", l("Orders","الطلبات"), b.served, 200)
            milestone("star", l("Perfect batches","الدفعات المثالية"), b.perfect, 50)
            milestone("coin", l("Lifetime earnings","إجمالي الدخل"), b.earned, 25_000)
            if b.crowned {
                milestone("compass", l("Sea voyages", "رحلات البحر"), b.port.finished, Voyage.allCases.count)
                milestone("pearl", l("Pearls", "اللآلئ"), b.port.pearls, Voyage.allCases.count)
                DockButton(desk: desk)
                if b.port.seenFountain {
                    WarmButton(title: l("See the fountain", "صورة النافورة"), art: "skiff0", shade: .butter) {
                        desk.open(.fountain)
                    }.accessibilityIdentifier("photo.fountain")
                }
                WarmButton(title: l("See the picnic photo", "صورة النزهة الملكية"), art: "crown", shade: .butter) {
                    desk.open(.celebration)
                }.accessibilityIdentifier("photo.picnic")
            } else {
                milestone("crown", l("Royal picnic","النزهة الملكية"), 0, 1)
            }
        }
    }
    private func meeting(_ guest: Regular) -> String {
        let l = desk.l
        if guest.id < desk.game.unlocked + desk.game.branches {
            return l("Visiting soon", "يزورك قريبًا")
        }
        switch guest {
        case .camel, .hedgehog:
            let recipe = l(guest == .camel ? Treat.tart.name : Treat.bun.name)
            return l("Unlock \(recipe.lowercased())", "افتح \(recipe)")
        case .duck: return l(District.rose.name)
        case .pup: return l(District.pier.name)
        default: return l("Visiting soon", "يزورك قريبًا")
        }
    }

    private func milestone(_ art: String, _ label: String, _ value: Int, _ goal: Int) -> some View {
        let l = desk.l
        return HStack {
            ItemRow(art: art, title: label, subtitle: "\(l.number(value)) / \(l.number(goal))")
            if value >= goal { Image(systemName: "checkmark.seal.fill").font(.title).foregroundStyle(Color.mintLeaf) }
        }
    }
}

struct LetterPage: View {
    let desk: Counter
    let guest: Regular
    let returnToTop: () -> Void
    var body: some View {
        let b = desk.game, l = desk.l
        let gotLetter = b.letters.contains(guest)
        if gotLetter {
            FoldedLetter(desk:desk, guest:guest, returnToTop:returnToTop)
                .id(guest)
            let gift = b.album.cookie(for:guest)
            WarmButton(title: gift == nil ? l("Decorate a cookie", "زيّن بسكويتة") : l("Edit cookie", "عدّل البسكويتة"),
                       art: "biscuit", cookie:gift) {
                desk.open(.piping(guest))
            }.accessibilityIdentifier("letter.cookie")
            ItemRow(art: guest.favorite.art, title: l(guest.favorite.name), subtitle: l("Favorite · +3 coins per order","الطلب المفضّل · ٣ عملات إضافية لكل طلب"))
        } else {
            Painting(guest.art, 155)
            Text(l(guest.name)).font(.title.weight(.black))
            Text(l("When \(l(guest.name)) returns with an envelope, solve the clue. Serve the right treat to get a letter.", "عندما يعود \(l(guest.name)) بظرف، حلّ التلميح وقدّم الطلب لتحصل على رسالة.")).multilineTextAlignment(.center)
            if !b.available.contains(guest.favorite) {
                let district = District.allCases.first { $0.specialty == guest.favorite } ?? .palm
                Text(l("Look for the recipe at \(l(district.name)).", "ابحث عن الوصفة في \(l(district.name)).")).font(.headline)
            }
        }
        WarmButton(title: l("Back to journal", "العودة لليوميات"), shade: .butter) { desk.open(.journal) }
            .accessibilityIdentifier("letter.journal")
            .onAppear {
                if desk.game.unread.remove(guest) != nil { desk.save() }
            }
    }
}

struct FeastPage: View {
    let desk: Counter
    var body: some View {
        let b = desk.game, l = desk.l
        Painting("basket", 103)
        Text(l("Pack one of everything for your regulars. The whole town is coming.", "جهّز حصّة من كل صنف لزبائنك الدائمين. البلدة كلها مدعوّة."))
            .font(.title3.weight(.heavy)).multilineTextAlignment(.center)
        ForEach(b.menu) { treat in
            HStack {
                Painting(treat.art, 45)
                Text(l(treat.name)).font(.headline)
                Spacer()
                if b.plates[treat.id].stock > 0 { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.mintLeaf).font(.title2) }
                else { Text(l("Needed","مطلوب")).font(.subheadline).foregroundStyle(Color.cherry) }
            }
        }
        let ready = b.menu.allSatisfy { b.plates[$0.id].stock > 0 }
        WarmButton(title: ready ? l("Host the picnic", "ابدأ النزهة") : l("Prepare missing treats", "حضّر الأصناف الناقصة")) {
            if ready { desk.celebrate() }
            else {
                for treat in b.menu where b.plates[treat.id].stock == 0 { desk.game.start(treat, now: Counter.now) }
                desk.save()
                desk.dismissPage()
            }
        }.accessibilityIdentifier("picnic")
    }
}
