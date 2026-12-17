import SwiftUI

struct ShopReceipt: Shape {
    func path(in rect: CGRect) -> Path {
        let count = max(1, Int(rect.width / 13))
        let step = rect.width / Double(count)
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        for i in 0..<count {
            let x = Double(i) * step
            p.addLine(to: CGPoint(x: x + step * 0.5, y: 4))
            p.addLine(to: CGPoint(x: x + step, y: 0))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        for i in 0..<count {
            let x = rect.maxX - Double(i) * step
            p.addLine(to: CGPoint(x: x - step * 0.5, y: rect.maxY - 5))
            p.addLine(to: CGPoint(x: x - step, y: rect.maxY))
        }
        p.closeSubpath()
        return p
    }
}

struct Perforation: View {
    var body: some View {
        GeometryReader { g in
            Path { path in
                path.move(to: .init(x: 0, y: 0.75))
                path.addLine(to: .init(x: g.size.width, y: 0.75))
            }
            .stroke(Color.caramel.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
        }
        .frame(height: 2)
        .accessibilityHidden(true)
    }
}

struct ReceiptPage: View {
    let desk: Counter
    @State private var plannedBreak = false
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let b = desk.game, l = desk.l
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        VStack(spacing: 14) {
            layout {
                Sign(book: b.album, size: 69)
                VStack(alignment: type.isAccessibilitySize ? .center : .leading, spacing: 3) {
                    Text(verbatim: b.bakeryName(l)).font(.title3.weight(.black))
                    Text(l(b.district.name)).font(.subheadline.weight(.semibold))
                }.fixedSize(horizontal: false, vertical: true)
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
            }
            Perforation()
            row(l("Orders filled", "طلبات مكتملة"), l.number(b.dayServed))
            row(l("Perfect batches", "دفعات مثالية"), l.number(b.dayPerfect))
            if b.stall.todaySold > 0 {
                row(l("Cookies sold · \(b.stall.todaySold)", "بسكويت مباع · \(l.number(b.stall.todaySold))"),
                    l("\(b.stall.todayRevenue) coins", "\(l.number(b.stall.todayRevenue)) عملة"))
            }
            row(l("Coins earned", "عملات مكتسبة"), l.number(b.dayIncome))
            Perforation()
            row(l("Closing bonus", "مكافأة اليوم"), "+\(l.number(b.closingReward))")
                .foregroundStyle(Color.mintLeaf)
        }
        .font(.body.weight(.semibold))
        .padding(.horizontal, 21).padding(.vertical, 24)
        .background { ShopReceipt().fill(.white).shadow(color: .cocoa.opacity(0.12), radius: 4, y: 4) }
        BonusTicket(desk: desk, source: .closing)
        VStack(spacing: 5) {
            Text(l("Choose tomorrow’s perk", "اختر ميزة الغد")).font(.title3.weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            if plannedBreak && desk.ads.canShowBreak(after: b) {
                Text(l("An ad will play before the next shift.", "سيظهر إعلان قبل بداية يوم العمل التالي."))
                    .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
            }
        }
        .onAppear { plannedBreak = desk.ads.canShowBreak(after: b) }
        ForEach(b.dailyOptions) { offer in
            Button { desk.tomorrow(offer, afterBreak: plannedBreak) } label: {
                HStack(spacing: 8) {
                    ItemRow(art: offer.art, title: l(offer.name), subtitle: l(offer.benefit))
                    Image(systemName: "chevron.forward").font(.headline)
                }.padding(12).enamel(.butter)
            }
            .buttonStyle(Press())
            .accessibilityIdentifier("perk.\(offer.id)")
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(name).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(value).fontWeight(.heavy).monospacedDigit().lineLimit(1).minimumScaleFactor(0.64)
        }.accessibilityElement(children: .combine)
    }
}

struct PicnicPage: View {
    let desk: Counter
    var body: some View {
        let l = desk.l
        let record = desk.game.picnic ?? PicnicRecord(bakery: desk.game)
        PicnicPhoto(record: record, l: l)
        Text(l("Five bakeries, one big table", "خمسة مخابز على مائدة واحدة"))
            .font(.title2.weight(.black)).multilineTextAlignment(.center)
        Text(l("After the last slice, Safi slips a price tag into your hand. It’s from the bell at your first shop. On the back are nine tiny signatures.",
               "بعد آخر قطعة، عطاك صافي بطاقة سعر جرس مخبزك الأول. قلبتها ولقيت عليها تسعة تواقيع صغيرة."))
            .font(.body.weight(.medium)).multilineTextAlignment(.center)
        HStack(spacing: 12) {
            Painting("crown", 50)
            Text(l("Picnic gift · 2,000 coins", "هدية النزهة · ٢٬٠٠٠ عملة")).font(.headline.weight(.heavy))
        }
        DockButton(desk: desk)
        WarmButton(title: l("Keep baking", "نواصل الخبز"), shade: .butter) { desk.dismissPage() }
            .accessibilityIdentifier("continue.baking")
        SharePostcard(scene: .picnic(record), l: l)
    }
}

struct PicnicPhoto: View {
    let record: PicnicRecord
    let l: Language
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        VStack(spacing: 8) {
            Image(decorative: "picnic")
                .resizable().scaledToFit()
                .accessibilityHidden(true)
            Text(l("Day \(l.number(record.day))  ·  \(l.number(record.orders)) orders",
                   "اليوم \(l.number(record.day))  ·  \(l.number(record.orders)) طلب"))
                .font(.headline.weight(.heavy))
                .monospacedDigit().multilineTextAlignment(.center).padding(.vertical, 5)
        }
        .padding(9)
        .background(.white)
        .overlay(alignment: .bottomTrailing) {
            if let sign = record.sign, !type.isAccessibilitySize {
                CookieArt(cookie: sign).frame(width: 47, height: 47)
                    .offset(x: 2, y: 2)
            }
        }
        .shadow(color: .cocoa.opacity(0.2), radius: 3, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l("A photo of all nine friends sharing your picnic under the lanterns. Day \(record.day), \(record.orders) orders.",
                               "صورة الأصدقاء التسعة يتقاسمون حلويات النزهة تحت الفوانيس. اليوم \(l.number(record.day))، \(l.number(record.orders)) طلب."))
    }
}

enum PostcardScene: Equatable {
    case picnic(PicnicRecord)
    case fountain(String, Bool)
    case shop(FrontPhoto)
    case island(IslandAlbum)
    case cookie(Cookie, Regular?)
}

/// Creates a local image to hand to the system share sheet. No networking,
/// account access, automatic sending or Photos permission is required.
struct Postcard: View {
    let scene: PostcardScene
    let l: Language
    private var name: String {
        let game = l("Honeydune Bakery", "مخبز هاني ديون")
        switch scene {
        case .fountain(let bakery, _): return bakery
        case .picnic(let photo): return photo.name ?? game
        case .shop: return game
        case .island(let album): return album.name
        case .cookie: return game
        }
    }
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 9) {
                Painting("shop", 49)
                Text(verbatim: name).font(.bun(26, .black)).minimumScaleFactor(0.66).lineLimit(1)
            }
            switch scene {
            case .island(let album): IslandPrint(album:album)
            case .shop(let photo):
                FrontScene(photo: photo)
                HStack(spacing: 12) {
                    Text(l(photo.site.name)).font(.bun(22, .heavy))
                    ShopStarsView(count: photo.stars, l: l)
                }
            case .fountain(_, let necklace):
                FountainPhoto(necklace: necklace, l: l)
                Text(l("From the fountain to the sea", "من النافورة إلى البحر")).font(.bun(20, .heavy))
            case .picnic(let record):
                PicnicPhoto(record: record, l: l)
                Text(l("The royal picnic","النزهة الملكية")).font(.bun(20, .heavy))
            case .cookie(let cookie, let guest):
                ZStack {
                    Tablecloth()
                    CookieArt(cookie: cookie).padding(17)
                        .shadow(color: .cocoa.opacity(0.3), radius: 2, y: 4)
                }.frame(width: 342, height: 333)
                if let guest {
                    HStack {
                        Painting(guest.happy, 66)
                        Text(l("A cookie for \(l(guest.name))", "بسكويتة لـ\(l(guest.name))")).font(.bun(22, .heavy))
                    }
                } else {
                    Text(l("My bakery cookie", "بسكويتة مخبزي")).font(.bun(22, .heavy))
                }
            }
        }
        .padding(.vertical, 21).padding(.horizontal, 18)
        .frame(width: 390)
        .foregroundStyle(Color.cocoa)
        .background(Color.vanilla)
        .overlay(Rectangle().inset(by: 8).stroke(Color.caramel.opacity(0.4), lineWidth: 1.5))
        .environment(\.layoutDirection, l == .ar ? .rightToLeft : .leftToRight)
        .environment(\.locale, l.locale)
        .environment(\.dynamicTypeSize, .large)
        .environment(\.colorScheme, .light)
        .fontDesign(.rounded)
    }

    @MainActor func render() -> UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}

/// Keeping the postcard closed must not rasterize a full print on every visit.
struct SharePostcard: View {
    let scene: PostcardScene
    let l: Language
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: {
            Label(l("View postcard", "عرض البطاقة"), systemImage: "photo")
                .font(.headline).foregroundStyle(Color.mintLeaf)
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(Press())
        .accessibilityIdentifier("postcard")
        .sheet(isPresented: $isOpen) {
            PostcardPreview(scene: scene, l: l)
                .environment(\.layoutDirection, l == .ar ? .rightToLeft : .leftToRight)
                .environment(\.locale, l.locale)
                .presentationCornerRadius(28)
                .presentationDragIndicator(.hidden)
        }
    }
}

struct PostcardPreview: View {
    let scene: PostcardScene
    let l: Language
    @Environment(\.dismiss) private var dismiss
    @State private var picture: Image?
    @State private var failed = false

    private var description: String {
        switch scene {
        case .island(let album): return album.alt
        case .shop(let photo):
            return photo.alt
        case .picnic(let record):
            return l("Nine friends at the picnic on day \(record.day), after \(record.orders) orders.",
                     "الأصدقاء التسعة في النزهة يوم \(l.number(record.day)) بعد \(l.number(record.orders)) طلب.")
        case let .fountain(name, necklace):
            let moment = l("Safi, Nunu and Fig watch a croissant float across the fountain in a lemon peel.",
                           "صافي ونونو وتين يشاهدون كرواسون يبحر في قشرة ليمون على ماء النافورة.")
            let pearls = necklace ? l(" All 15 pearls.", " جمعوا كل اللآلئ الخمس عشرة.") : ""
            return name + " · " + moment + pearls
        case .cookie(let cookie, let guest):
            let title = guest.map { l("A cookie for \(l($0.name))", "بسكويتة لـ\(l($0.name))") } ?? l("My bakery cookie", "بسكويتة مخبزي")
            let colors = Icing.allCases.filter { color in cookie.ribbons.contains { $0.color == color } }.map { l($0.name) }
            return ([title] + colors).joined(separator: l(", ", "، "))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(l("My postcard", "بطاقتي")).font(.title2.weight(.black))
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Ornament(symbol: "xmark", label: l("Close postcard", "إغلاق البطاقة")) { dismiss() }
                    .accessibilityIdentifier("postcard.close")
            }
            .padding(.horizontal, 18).padding(.vertical, 16)
            if let picture {
                picture.resizable().scaledToFit()
                    .accessibilityLabel(description)
                    .accessibilityIdentifier("postcard.preview")
                    .shadow(color: .cocoa.opacity(0.32), radius: 5, x: 1, y: 5)
                    .padding(18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { Image(decorative: "counter").resizable().scaledToFill() }
                    .clipped()
                ShareLink(item: picture, preview: SharePreview(l("Honeydune Bakery", "مخبز هاني ديون"), image: picture)) {
                    Label(l("Share postcard", "شارك البطاقة"), systemImage: "square.and.arrow.up")
                        .font(.headline.weight(.heavy)).foregroundStyle(Color.white)
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .enamel(.mintLeaf, radius: 17, depth: 3)
                }
                .accessibilityIdentifier("postcard.share")
                .buttonStyle(Press())
                .padding(18)
            } else if failed {
                Text(l("Couldn’t make this postcard. Close it and try again.",
                       "تعذّر تجهيز البطاقة. أغلقها وحاول مرة ثانية."))
                    .padding().frame(maxHeight: .infinity)
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(Color.cocoa)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.butter.ignoresSafeArea())
        .task(id: scene) {
            guard let image = Postcard(scene: scene, l: l).render() else {
                failed = true
                return
            }
            picture = Image(uiImage: image)
        }
    }
}
