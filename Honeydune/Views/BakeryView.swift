import SwiftUI

/// All measurements are local to the available play area. This also handles
/// short windows and live width changes without inferring a phone model.
struct CounterLayout: Equatable {
    let columns: Bool
    let useList: Bool
    let compact: Bool
    let sky: CGSize
    let bench: CGSize
    let strip: CGFloat
    let bar: CGFloat
    let row: CGFloat
    let guests: CGFloat

    init(size: CGSize) {
        columns = size.width >= 644 && size.width >= size.height * 1.14
        useList = size.width < 318 || (columns ? size.height < 308 : size.height < 560)
        if columns {
            let half = floor(size.width / 2)
            sky = CGSize(width: half, height: size.height)
            bench = CGSize(width: size.width - half, height: size.height)
        } else {
            // Keep a short counter usable without making it shrink when
            // the window grows across the compact breakpoint.
            let lower = round(min(size.height * 0.495, max(330, size.height * 0.478)))
            bench = CGSize(width: size.width, height: lower)
            sky = CGSize(width: size.width, height: size.height - lower)
        }
        compact = bench.height < 350 || bench.width < 360
        strip = compact ? 44 : 48
        bar = compact ? 67 : 76
        row = max(0, (bench.height - bar - strip - 8) / 2)
        guests = max(0, min(sky.height - (compact ? 110 : 116), sky.width * (columns ? 0.67 : 0.55)))
    }
}

struct BakeryView: View {
    let desk: Counter
    @State private var delivery = HandDelivery()
    @Environment(\.layoutDirection) private var direction
    @Environment(\.scenePhase) private var phase
    private var l: Language { desk.l }

    var body: some View {
        GeometryReader { proxy in
            let plan = CounterLayout(size: proxy.size)
            Group {
                if plan.useList {
                    ExpandedCounter(desk: desk)
                } else {
                    let layout = plan.columns ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                    layout {
                        market(plan)
                        workbench(plan)
                    }
                    .foregroundStyle(Color.cocoa)
                    .overlayPreferenceValue(CounterFrames.self) { frames in
                        TillFlights(desk: desk, bounds: frames)
                    }
                    .overlay { CarriedOrder(delivery: delivery, desk: desk) }
                    .coordinateSpace(name: HandDelivery.space)
                }
            }
            .onChange(of: proxy.frame(in: .global)) { delivery.cancelDrag() }
            .onChange(of: direction) { delivery.cancelDrag() }
            .onChange(of: phase) { delivery.cancelDrag() }
            .onChange(of: desk.page) { delivery.cancelDrag() }
        }
    }

    private func market(_ layout: CounterLayout) -> some View {
        ZStack(alignment: .bottom) {
            MarketSky(site: desk.game.district, resting: desk.page != nil || desk.diskStatus != .clean)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            if desk.game.decorations.contains(.lanterns) { Lights(height: 118) }
            if desk.game.decorations.contains(.garland) { Flowers() }
            VStack(spacing: 0) {
                CounterHeader(desk: desk, compact: layout.compact, width: layout.sky.width)
                    .padding(.top, layout.compact ? 12 : 5)
                if let job = desk.game.box {
                    HStack {
                        Spacer()
                        Button { desk.open(.packing(job)) } label: {
                            HStack(spacing: 5) {
                                Painting("parcel", layout.compact ? 29 : 35)
                                Text(l("Gift box", "علبة هدية")).font(.bun(layout.compact ? 13 : 15, .heavy))
                                Image(systemName: "chevron.forward").font(.system(size: 11, weight: .bold))
                            }
                            .padding(.leading, 5).padding(.trailing, 10)
                            .frame(height: layout.compact ? 33 : 40)
                            .enamel(.honey, radius: 17)
                            .frame(minHeight: 44)
                        }.buttonStyle(Press())
                            .accessibilityIdentifier("gift.box")
                            .accessibilityValue(l("Earn \(job.reward) coins", "المكافأة \(l.number(job.reward)) عملة"))
                        Spacer()
                    }.frame(maxHeight: .infinity)
                } else {
                    Spacer(minLength: 1)
                }
                WaitingGuests(desk: desk, delivery: delivery, height: layout.guests, short: layout.compact)
                    .padding(.horizontal, 7)
                    .frame(height: layout.guests)
            }
        }
        .frame(width: layout.sky.width, height: layout.sky.height)
        .clipped()
        .overlay(alignment: .bottom) {
            if layout.columns {
                // Keep the customers behind the same wooden sill even when
                // the trays move beside them in a wider window.
                GeometryReader { size in
                    Image(decorative: "counter").resizable().scaledToFill()
                        .frame(width: size.size.width, height: size.size.height, alignment: .top)
                        .clipped()
                }
                .ignoresSafeArea(.container, edges: [.leading, .bottom])
                .frame(height: 19)
                .allowsHitTesting(false)
            }
        }
        .background {
            GeometryReader { canvas in
                Image(decorative: desk.game.district.art)
                    .resizable().scaledToFill()
                    .frame(width: canvas.size.width, height: canvas.size.height, alignment: .top)
                    .clipped()
            }
            .ignoresSafeArea(.container, edges: layout.columns ? [.top, .bottom, .leading] : [.top, .horizontal])
        }
    }

    private func workbench(_ layout: CounterLayout) -> some View {
        VStack(spacing: 0) {
            CounterGuide(desk: desk, short: layout.compact)
                .frame(height: layout.strip)
            VStack(spacing: 5) {
                ForEach(0..<2, id: \.self) { r in
                    HStack(spacing: 3) {
                        ForEach(desk.game.menu[(r * 3)..<(r * 3 + 3)]) { food in
                            TrayView(desk: desk, treat: food, height: layout.row)
                                .modifier(LiftFromPlate(delivery: delivery, food: food, desk: desk))
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 3)
            LowerBar(desk: desk, short: layout.compact, columns: layout.columns)
                .padding(.horizontal, 12)
                .frame(height: layout.bar)
        }
        .frame(width: layout.bench.width, height: layout.bench.height)
        .background {
            Image(decorative: "counter").resizable()
                .ignoresSafeArea(.container, edges: layout.columns ? [.top, .bottom, .trailing] : [.bottom, .horizontal])
            if desk.game.decorations.contains(.cloth) {
                Tablecloth().padding(.bottom, layout.bar).padding(.top, layout.strip - 3)
            }
        }
    }
}

private struct CounterHeader: View {
    let desk: Counter
    let compact: Bool
    let width: CGFloat
    private var l: Language { desk.l }
    var body: some View {
        let game = desk.game
        let small = width < 369
        let walletWidth = small ? min(104, width - 222) : min(138, width - 244)
        HStack(spacing: small ? 5 : 8) {
            Button { desk.open(game.awaitingChoice ? .closeDay : .front(game.district, .shop)) } label: {
                HStack(spacing: small ? 4 : 6) {
                    Sign(book: game.album, size: small ? 30 : (compact ? 37 : 43), fallback: game.crowned ? "crown" : "shop")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(l(game.district.name))
                            .font(.bun(compact ? 15 : 17, .heavy))
                            .minimumScaleFactor(0.73).lineLimit(1)
                        HStack(spacing: small ? 4 : 6) {
                            Text(l("Day \(l.number(game.day))", "اليوم \(l.number(game.day))"))
                            Image(systemName: "person.2.fill").font(.system(size: 11))
                            Text("\(l.number(game.dayServed))/\(l.number(game.dayGoal))")
                                .monospacedDigit().environment(\.layoutDirection, .leftToRight)
                        }
                        .font(.bun(12, .bold)).lineLimit(1).minimumScaleFactor(0.68)
                    }
                }
                .padding(.leading, 5).padding(.trailing, small ? 7 : 11)
                .frame(height: compact ? 47 : 54)
                .enamel(radius: 17)
            }.buttonStyle(Press())
                .accessibilityLabel(l("\(l(game.district.name)), Day \(game.day), served \(game.dayServed) of \(game.dayGoal)", "\(l(game.district.name))، اليوم \(l.number(game.day))، خدمت \(l.number(game.dayServed)) من \(l.number(game.dayGoal))"))
                .accessibilityHint(l("See your storefront and shop stars", "اعرض واجهة المخبز ونجوم الفرع"))
                .accessibilityIdentifier("today")
            Spacer(minLength: 0)
            TillButton(desk: desk, size: small ? 16 : (compact ? 18 : 20), counterWidth: walletWidth)
                .anchorPreference(key: CounterFrames.self, value: .bounds) { [.till: $0] }
            Ornament(symbol: "gearshape.fill", label: l("Settings", "الإعدادات")) { desk.open(.settings) }
                .accessibilityIdentifier("settings")
        }
        .padding(.horizontal, small ? 9 : 13)
    }
}

struct CounterGuide: View {
    let desk: Counter
    let short: Bool
    var body: some View {
        let guide = desk.guide
        Button { desk.open(guide.page) } label: {
            HStack(spacing: 6) {
                if let art = guide.art { Painting(art, short ? 19 : 23) }
                Text(guide.text).font(.bun(short ? 15 : 16, .heavy))
                    .lineLimit(1).minimumScaleFactor(0.73)
                Image(systemName: guide.page == .help ? "questionmark.circle" : "chevron.forward")
                    .font(.system(size: guide.page == .help ? 15 : 12, weight: .bold))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .frame(height: 34)
            .foregroundStyle(Color.cocoa)
            .enamel(guide.page == .feast ? .honey : .vanilla, radius: 16, depth: 2)
            .frame(minHeight: 44)
        }
        .buttonStyle(Press())
        .padding(.horizontal, 12)
        .accessibilityHint(guide.page == .help ? desk.l("How to play", "طريقة اللعب") : desk.l("Open details","عرض التفاصيل"))
        .accessibilityIdentifier("guide")
    }
}

private struct LowerBar: View {
    let desk: Counter
    let short: Bool
    let columns: Bool
    var body: some View {
        let l = desk.l
        HStack(spacing: 3) {
            link(.shop, "shop", l("Upgrades", "تطوير"), "shop", false)
            link(.map, "map", l("Map", "الخريطة"), "map", desk.game.nextStop.map { desk.game.canOpen($0) } ?? false)
            link(.cookies, "biscuit", l("Cookies", "بسكويت"), "cookies", !desk.game.openRequests.isEmpty)
            link(.journal, "journal", l("Journal", "اليوميات"), "journal", !desk.game.unread.isEmpty)
        }
        .background(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(colors: [Color.butter, Color.vanilla], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) {
                    VStack(spacing: 0) {
                        Rectangle().fill(Color.cocoa).frame(height: 2)
                        Rectangle().fill(Color.honey).frame(height: 2)
                        Rectangle().fill(Color.crust).frame(height: 2)
                    }
                }
                .ignoresSafeArea(.container, edges: columns ? [.trailing, .bottom] : [.horizontal, .bottom])
                .frame(height: 128).padding(.horizontal, -12).offset(y: 5)
        }
    }

    private func link(_ page: Page, _ image: String, _ name: String, _ id: String, _ flag: Bool) -> some View {
        let stock = page == .cookies ? desk.game.stall.stock : 0
        let amount = desk.l.number(stock)
        let new = flag ? desk.l("New","جديد") : ""
        let prefix = flag ? new + " · " : ""
        return Button { desk.open(page) } label: {
            Text(name)
                .font(.bun(short ? 13 : 15, .heavy))
                .foregroundStyle(Color.cocoa).lineLimit(1).minimumScaleFactor(0.78)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: short ? 22 : 24)
                .padding(.top, short ? 38 : 45)
                .contentShape(.rect)
        }
        .buttonStyle(Press())
        .overlay(alignment: .top) {
            Group {
                if page == .cookies {
                    CookieArt(cookie: desk.game.album.signature ?? .sample)
                        .frame(width: short ? 36 : 42, height: short ? 39 : 46)
                } else {
                    Painting(image, short ? 39 : 46)
                }
            }
            .shadow(color: Color.cocoa.opacity(0.30), radius: 1.5, y: 2)
            .overlay(alignment: .bottomLeading) {
                if stock > 0 {
                    Text(amount).font(.bun(12, .black)).foregroundStyle(.white)
                        .frame(width: 21, height: 21)
                        .background(Color.mintLeaf, in: .circle)
                        .overlay { Circle().stroke(Color.vanilla, lineWidth: 1.6) }
                        .offset(x: desk.l == .en ? -5 : 5)
                }
            }
            .overlay(alignment: .topTrailing) {
                if flag { Circle().fill(Color.cherry).stroke(.white, lineWidth: 2).frame(width: 13, height: 13) }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .accessibilityIdentifier(id)
        .accessibilityLabel(name)
        .accessibilityValue(stock > 0 ? desk.l("\(prefix)\(amount) left to sell", "\(prefix)متبقّي للبيع \(amount)") : new)
    }
}
