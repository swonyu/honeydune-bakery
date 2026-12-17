import SwiftUI

struct GamePage: View {
    let desk: Counter
    let page: Page
    private var l: Language { desk.l }
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        GeometryReader { frame in
            VStack(spacing: 0) {
                header
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 20) {
                            if showWallet && type.isAccessibilitySize {
                                CoinLabel(value: desk.game.coins, language: l, size: 25)
                            }
                            content(frame.size.height, reader)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 18).padding(.vertical, 18)
                        .padding(.bottom, 32)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                }
                if showsBanner && !type.isAccessibilitySize {
                    SponsorFooter(ads: desk.ads, l: l, size: frame.size)
                }
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(Color.cocoa)
        .background(Color.vanilla.ignoresSafeArea())
        .interactiveDismissDisabled(page == .closeDay || page == .welcome || editing || onChart)
    }

    private var showsBanner: Bool {
        switch page {
        case .journal, .recipeBook, .island, .front(_, .shop): true
        default: false
        }
    }

    private var editing: Bool {
        if case .piping = page { return true }
        return false
    }

    private var onChart: Bool {
        if case .voyage = page { return true }
        return false
    }
    private var onWater: Bool {
        switch page {
        case .voyage, .log, .arrival, .fountain: true
        default: false
        }
    }
    private var editingFront: District? {
        if case let .front(site, mode) = page, mode == .decorate || mode == .name { return site }
        return nil
    }
    private var showWallet: Bool {
        if case .front(_, .decorate) = page { return true }
        if case .island = page { return true }
        return page == .shop || page == .journal || page == .recipeBook || page == .selling || page == .harbor || page == .till
    }

    private var header: some View {
        HStack(spacing: 10) {
            if page == .advertising || page == .privacy {
                Ornament(symbol: "chevron.backward", label: l("Settings", "الإعدادات")) { desk.open(.settings) }
                    .accessibilityIdentifier(page == .privacy ? "policy.back":"ads.back")
            }
            if onWater || page == .harbor {
                Ornament(symbol: "chevron.backward", label: page == .harbor ? l("Bakery map", "خريطة المخابز") : l("Nunu’s dock", "مرسى نونو")) {
                    desk.open(page == .harbor ? .map : .harbor)
                }
                .accessibilityIdentifier("boat.back")
            }
            if editing || page == .selling {
                Ornament(symbol: "chevron.backward", label: l("Cookie tin", "علبة البسكويت")) { desk.open(.cookies) }
                    .accessibilityIdentifier("cookie.back")
            }
            if let editingFront {
                Ornament(symbol: "chevron.backward", label: l("Storefront", "واجهة المخبز")) {
                    desk.open(.front(editingFront, .shop))
                }.accessibilityIdentifier("front.back")
            }
            Text(title).font(.title2.weight(.black)).accessibilityAddTraits(.isHeader)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            Spacer(minLength: 3)
            if showWallet && !type.isAccessibilitySize {
                CoinLabel(value: desk.game.coins, language: l, size: 17)
            }
            if page != .closeDay && page != .welcome {
                Ornament(symbol: "xmark", label: l("Close", "إغلاق")) { desk.dismissPage() }
                    .accessibilityIdentifier("dismiss")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18).padding(.bottom, 16)
        .background(Color.butter)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.caramel.opacity(0.35)).frame(height: 1.5) }
    }

    @ViewBuilder private func content(_ height: CGFloat, _ reader: ScrollViewProxy) -> some View {
        switch page {
        case .harbor: HarborPage(desk: desk)
        case .voyage(let trip): ChartPage(desk: desk, trip: trip, height: height).id(trip)
        case .log(let trip): LogPage(desk: desk, trip: trip)
        case .arrival(let receipt): LogPage(desk: desk, trip: receipt.trip, receipt: receipt)
        case .fountain: FountainPage(desk: desk)
        case let .front(site, mode): FrontPage(desk: desk, site: site, mode: mode)
        case .packing(let job): GiftBoxPage(desk: desk, order: job)
        case .packed(let job): BoxReceipt(desk: desk, order: job)
        case .cookies: CookieShelf(desk: desk)
        case .selling: CookieTray(desk: desk)
        case .piping(let guest):
            CookieStudio(desk: desk, guest: guest, diameter: min(327, max(198, height - (guest == nil ? 372 : 443))))
        case .keepsake(let guest, let reward): FinishedCookie(desk: desk, guest: guest, reward: reward)
        case .shop: MarketPage(desk: desk)
        case .island(let focus): DistrictPage(desk: desk, focus: focus)
        case .journal, .recipeBook: JournalPage(desk: desk, startTab: page == .recipeBook ? 1 : 0)
        case .till: TillPage(desk: desk)
        case .settings: OptionsPage(desk: desk)
        case .advertising: AdPrivacyPage(desk: desk)
        case .privacy: PlayerPrivacyPage(desk: desk)
        case .noAds: NoAdsPage(desk: desk)
        case .backups: BackupPage(desk: desk)
        case .help: HowToPage(desk: desk)
        case .closeDay: ReceiptPage(desk: desk)
        case .riddle(let lane): CluePage(desk: desk, lane: lane)
        case .recipe(let food): RecipePage(desk: desk, food: food)
        case .letter(let guest):
            LetterPage(desk: desk, guest: guest) {
                reader.scrollTo(guest, anchor: .top)
            }
        case .feast: FeastPage(desk: desk)
        case .celebration: PicnicPage(desk: desk)
        case .welcome:
            Painting("runner", 158)
            Text(l("Your team kept the ovens warm", "فريقك واصل العمل")).font(.title2.weight(.heavy)).multilineTextAlignment(.center)
            CoinLabel(value: desk.away, language: l, size: 35)
            Text(l("Added to your till while you were away. Your team can earn for up to four hours at a time.", "أُضيف المبلغ إلى رصيدك أثناء غيابك. يواصل الفريق العمل لأربع ساعات كحد أقصى في كل مرة."))
                .multilineTextAlignment(.center)
            WarmButton(title: l("Back to the counter", "العودة للمخبز")) { desk.dismissPage() }
            BonusTicket(desk: desk, source: .team(desk.away))
        }
    }

    private var title: String {
        switch page {
        case .harbor: l("Nunu’s dock", "مرسى نونو")
        case .voyage(let trip): l("Voyage \(trip.number)", "الرحلة \(l.number(trip.number))")
        case .log: l("Logbook", "سجلّ الرحلات")
        case .arrival: l("Land ho!", "وصلنا!")
        case .fountain: l("The fountain", "النافورة")
        case .front(let site, .shop): l(site.name)
        case .front(_, .decorate): l("Decorate", "تزيين")
        case .front(_, .opening): l("Grand opening", "يوم الافتتاح")
        case .front(_, .name): l("Bakery name", "اسم المخبز")
        case .packing: l("Gift box", "علبة هدية")
        case .packed: l("Delivered!", "وصل الطلب!")
        case .cookies: l("Cookie tin", "علبة البسكويت")
        case .selling: l("Sell cookies", "بيع البسكويت")
        case .piping(let guest): guest.map { l($0.pattern.name) } ?? l("Shop sign", "لافتة المخبز")
        case .keepsake(let guest, _): guest == nil ? l("New shop sign", "لافتتك الجديدة") : l("Gift delivered", "وصلت الهدية")
        case .shop: l("Upgrades", "تطوير المخبز")
        case .island: l("Bakery map", "خريطة المخابز")
        case .journal, .recipeBook: l("Journal", "اليوميات")
        case .till: l("The till", "الصندوق")
        case .settings: l("Settings", "الإعدادات")
        case .advertising: l("Ads & privacy", "الإعلانات والخصوصية")
        case .privacy: l("Privacy policy","سياسة الخصوصية")
        case .noAds: l("Remove Ads", "إزالة الإعلانات")
        case .backups: l("Saved game", "حفظ اللعبة")
        case .help: l("At the counter", "طريقة اللعب")
        case .recipe: l("Recipe card", "بطاقة الوصفة")
        case .closeDay: l("Day \(l.number(desk.game.day)) complete", "اكتمل اليوم \(l.number(desk.game.day))")
        case .riddle: l("A little clue", "تلميح صغير")
        case .letter(let guest):
            desk.game.letters.contains(guest) ? l("A letter for you", "رسالة لك") : l("Regulars", "الزبائن")
        case .feast: l("Royal picnic", "النزهة الملكية")
        case .celebration: l("Honeydune", "هاني ديون")
        case .welcome: l("Welcome back", "أهلًا بعودتك")
        }
    }
}

struct ItemRow: View {
    let art: String
    let title: String
    let subtitle: String
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            Painting(art, 59)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline.weight(.heavy))
                Text(subtitle).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

struct SegmentBar: View {
    let titles: [String]
    @Binding var selected: Int
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 7)) : AnyLayout(HStackLayout(spacing: 7))
        layout {
            ForEach(titles.indices, id: \.self) { index in
                Button { selected = index } label: {
                    Text(titles[index]).font(.subheadline.weight(.heavy))
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected == index ? Color.white : .cocoa)
                        .enamel(selected == index ? .mintLeaf : .vanilla, radius: 15, depth: 2)
                }
                .buttonStyle(Press())
                .accessibilityAddTraits(index == selected ? .isSelected : [])
                .accessibilityIdentifier("section.\(index)")
            }
        }
    }
}
