import SwiftUI

struct FrontPage: View {
    let desk: Counter
    let site: District
    let mode: FrontMode
    private var b: Bakery { desk.game }
    private var l: Language { desk.l }
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        switch mode {
        case .decorate: FrontEditor(desk: desk, site: site)
        case .name: ShopNameEditor(desk: desk, site: site)
        case .opening: opening
        case .shop: profile
        }
    }

    private var photo: FrontPhoto { FrontPhoto(game: b, site: site, l: l) }

    @ViewBuilder private var opening: some View {
        FrontScene(photo: photo)
            .frame(maxWidth: 316)
            .overlay { OpeningConfetti() }
        VStack(spacing: 4) {
            Text(l("Shop \(l.number(site.id + 1)) of 5", "المخبز \(l.number(site.id + 1)) من ٥"))
                .font(.headline.weight(.bold)).foregroundStyle(Color.mintLeaf)
            Text(l(site.name)).font(.title.weight(.black)).accessibilityAddTraits(.isHeader)
        }.multilineTextAlignment(.center)
        ItemRow(art: site.specialty.art, title: l(site.specialty.name), subtitle: l(site.custom))
        WarmButton(title: l("Start serving", "قدّم الطلبات")) { desk.dismissPage() }
            .accessibilityIdentifier("open.counter")
        WarmButton(title: l("Decorate the storefront", "زيّن واجهة المخبز"), art: "outdoor0", shade: .butter) {
            desk.open(.front(site, .decorate))
        }.accessibilityIdentifier("front.style")
        Text(l("Tap the shop name at the counter to come back here.", "اضغط على اسم الفرع في المخبز للرجوع إلى الواجهة."))
            .font(.footnote.weight(.medium)).multilineTextAlignment(.center)
    }

    @ViewBuilder private var profile: some View {
        FrontScene(photo: photo)
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 11)) : AnyLayout(HStackLayout(spacing: 11))
        layout {
            WarmButton(title: l("Decorate", "تزيين"), art: "outdoor0") { desk.open(.front(site, .decorate)) }
                .accessibilityIdentifier("front.style")
            WarmButton(title: l("Rename", "تغيير الاسم"), shade: .butter) { desk.open(.front(site, .name)) }
                .accessibilityIdentifier("front.name")
        }
        if site == b.district {
            HStack {
                Text(l("Day \(l.number(b.day))", "اليوم \(l.number(b.day))")).font(.headline.weight(.bold))
                Spacer(minLength: 6)
                Text(l("\(l.number(b.dayServed)) of \(l.number(b.dayGoal)) served",
                       "خدمت \(l.number(b.dayServed)) من \(l.number(b.dayGoal))"))
                    .font(.headline.weight(.bold)).monospacedDigit()
            }.accessibilityElement(children: .combine)
        }
        ShopProgress(b: b, site: site, l: l)
        if site != b.district {
            WarmButton(title: l("Visit \(l(site.name))", "زر \(l(site.name))"), art: site.specialty.art) {
                desk.travel(site)
            }.accessibilityIdentifier("front.visit")
        }
        WarmButton(title: b.album.signature == nil ? l("Draw a cookie sign", "ارسم لافتة بسكويت") :
                        l("Edit my cookie sign", "عدّل لافتة البسكويت"), art: "biscuit", shade: .butter) {
            desk.open(.piping(nil))
        }.accessibilityIdentifier("front.sign")
        SharePostcard(scene: .shop(photo), l: l)
        Button { desk.open(.help) } label: {
            Label(l("How to play", "طريقة اللعب"), systemImage: "questionmark.circle")
                .frame(minHeight: 46).font(.headline)
        }.buttonStyle(Press()).accessibilityIdentifier("front.how")
    }
}

private struct ShopProgress: View {
    let b: Bakery
    let site: District
    let l: Language
    @Environment(\.dynamicTypeSize) private var type
    private var stars: ShopStars { b.stars(at: site) }

    var body: some View {
        let title = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 9)) : AnyLayout(HStackLayout())
        VStack(spacing: 14) {
            title {
                Text(l("Shop stars", "نجوم الفرع")).font(.title3.weight(.black))
                    .accessibilityAddTraits(.isHeader)
                if !type.isAccessibilitySize { Spacer(minLength: 4) }
                ShopStarsView(count: stars.count, l: l)
                    .accessibilityIdentifier("front.rating")
            }
            row("heart", l("Guests served", "طلبات مكتملة"), stars.guests, stars.guestGoal)
            row(site.specialty.art,
                l("\(l(site.specialty.name)) orders", "طلبات \(l(site.specialty.name))"),
                stars.specials, stars.specialGoal)
            row("parcel", l("Gift boxes sent", "علب هدايا مرسلة"), stars.boxes, 3)
            Perforation()
            ItemRow(art: site.prize.art, title: l(site.prize.title),
                    subtitle: stars.complete ?
                    l("Yours to display. This bakery earns 2 extra coins per minute.", "الزينة صارت لك. يكسب الفرع عملتين إضافيتين في الدقيقة.") :
                    l("Earn all 3 stars here for this decoration and 2 extra coins per minute.", "اجمع نجوم الفرع الثلاثة لتحصل على هذه الزينة وعملتين إضافيتين في الدقيقة."))
        }
        .padding(16).background(.white.opacity(0.8), in: .rect(cornerRadius: 19))
    }

    private func row(_ art: String, _ title: String, _ progress: Int, _ target: Int) -> some View {
        let label = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5)) : AnyLayout(HStackLayout(spacing: 5))
        return HStack(spacing: 10) {
            Painting(art, 35)
            label {
                Text(title).fixedSize(horizontal: false, vertical: true).font(.subheadline.weight(.bold))
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                Text("\(l.number(min(progress, target)))/\(l.number(target))")
                    .font(.subheadline.weight(.heavy)).monospacedDigit().fixedSize()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if progress >= target { Painting("star", 25) }
            else { Image(systemName: "star").font(.headline.weight(.heavy)).foregroundStyle(Color.caramel).frame(width: 25) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(l("\(min(progress, target)) of \(target)", "\(l.number(min(progress, target))) من \(l.number(target))"))
    }
}

private struct ShopNameEditor: View {
    let desk: Counter
    let site: District
    @State private var raw: String
    @FocusState private var typing: Bool
    private var l: Language { desk.l }
    private var cleaned: String { ShopStreet.signText(raw) }
    private var allowed: Bool { !cleaned.isEmpty || raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(desk: Counter, site: District) {
        self.desk = desk
        self.site = site
        _raw = State(initialValue: desk.game.street?.name ?? "")
    }

    var body: some View {
        Text(l("One name for all five bakeries", "اسم واحد لكل المخابز"))
            .font(.title3.weight(.heavy)).multilineTextAlignment(.center)
        TextField(l("Honeydune Bakery", "مخبز هاني ديون"), text: $raw)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .font(.title3.weight(.heavy))
            .padding(15)
            .background(.white, in: .rect(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.crust, lineWidth: 2))
            .accessibilityLabel(l("Bakery name", "اسم المخبز"))
            .accessibilityIdentifier("edit.name")
            .focused($typing)
            .onChange(of: raw) { _, value in
                if value.utf8.count > 256 { raw = ShopStreet.signText(value) }
            }
            .submitLabel(.done)
            .onSubmit { if allowed { save() } }
        Text(l("Up to 18 letters and numbers. Leave it blank to use the original name.", "حتى ١٨ حرفًا ورقمًا. اترك الخانة فارغة لاستعادة الاسم الأصلي."))
            .multilineTextAlignment(.center).font(.subheadline)
        if !allowed {
            Text(l("Add a letter or number to your name.", "أضف حرفًا أو رقمًا إلى الاسم."))
                .foregroundStyle(Color.cherry).font(.headline)
        }
        WarmButton(title: l("Put up the sign", "علّق اللافتة")) { save() }
            .accessibilityIdentifier("name.save").disabled(!allowed)
        let photo = preview
        FrontScene(photo: photo).frame(maxWidth: 290)
        Text(l("Your sign appears on shop photos and receipts.", "تظهر اللافتة في صور المخابز والفواتير."))
            .font(.footnote.weight(.medium)).multilineTextAlignment(.center)
    }

    private var preview: FrontPhoto {
        var copy = desk.game
        copy.rename(allowed ? cleaned : "")
        return FrontPhoto(game: copy, site: site, l: l)
    }

    private func save() {
        guard desk.game.rename(raw) else { return }
        typing = false
        desk.save()
        desk.open(.front(site, .shop))
    }
}

private struct OpeningConfetti: View {
    @Environment(\.quietGame) private var quiet
    @State private var start = Date()
    @State private var playing = true

    var body: some View {
        if !quiet && playing {
            TimelineView(.animation(minimumInterval: 1.0 / 36)) { clock in
                let time = clock.date.timeIntervalSince(start)
                Canvas { canvas, size in
                    let colors: [Color] = [.honey, .cherry, .lagoon, .mintLeaf, .white]
                    for i in 0..<46 {
                        let delay = Double(i % 11) * 0.068
                        let t = (time - delay) / 1.84
                        guard t > 0, t < 1 else { continue }
                        let index = Double(i)
                        let x = (Double((i * 13 + 1) % 47) / 47.0 + 0.05 * sin(index + t * 6)) * size.width
                        let y = t * (0.48 + 0.61 * t) * size.height
                        var piece = canvas
                        piece.translateBy(x: x, y: y)
                        piece.rotate(by: .radians(index + t * 7))
                        piece.opacity = min(1, (1 - t) * 3.6)
                        let rect = CGRect(x: -2.7, y: -4.6, width: 5.4, height: 9.2)
                        piece.fill(Path(roundedRect: rect, cornerRadius: 1.8), with: .color(colors[i % colors.count]))
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 18))
            .allowsHitTesting(false).accessibilityHidden(true)
            .task {
                try? await Task.sleep(for: .seconds(2.7))
                if !Task.isCancelled { playing = false }
            }
        }
    }
}

