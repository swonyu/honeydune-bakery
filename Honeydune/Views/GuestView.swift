import SwiftUI

private struct TicketShape: Shape {
    func path(in rect: CGRect) -> Path {
        let box = CGRect(x: 1, y: 1, width: rect.width - 2, height: rect.height - 12)
        let r = min(22, box.height * 0.4)
        var p = Path()
        p.move(to: CGPoint(x: box.midX - 8, y: box.maxY))
        p.addLine(to: CGPoint(x: box.minX + r, y: box.maxY))
        p.addQuadCurve(to: CGPoint(x: box.minX, y: box.maxY - r), control: CGPoint(x: box.minX, y: box.maxY))
        p.addLine(to: CGPoint(x: box.minX, y: box.minY + r))
        p.addQuadCurve(to: CGPoint(x: box.minX + r, y: box.minY), control: CGPoint(x: box.minX, y: box.minY))
        p.addLine(to: CGPoint(x: box.maxX - r, y: box.minY))
        p.addQuadCurve(to: CGPoint(x: box.maxX, y: box.minY + r), control: CGPoint(x: box.maxX, y: box.minY))
        p.addLine(to: CGPoint(x: box.maxX, y: box.maxY - r))
        p.addQuadCurve(to: CGPoint(x: box.maxX - r, y: box.maxY), control: CGPoint(x: box.maxX, y: box.maxY))
        p.addLine(to: CGPoint(x: box.midX + 8, y: box.maxY))
        p.addLine(to: CGPoint(x: box.midX, y: box.maxY + 10))
        p.closeSubpath()
        return p
    }
}

struct GuestView: View {
    let desk: Counter
    let lane: Int
    let height: CGFloat
    let compact: Bool
    let gestures: Bool
    let occupied: Bool
    let offering: Treat?
    @State private var anticipating: Order.ID?
    private struct Status: Equatable {
        let id: Order.ID
        let state: TicketState
    }
    @Environment(\.quietGame) private var quiet
    private var l: Language { desk.l }

    var body: some View {
        let sale = desk.sales[lane]
        let order = sale?.order ?? desk.game.orders[lane]
        let state = desk.game.state(of: order)
        let missing = desk.game.missing(order)
        let pay = sale?.coins ?? desk.game.total(order)
        let allowsPose = gestures && sale == nil
        let matches = offering.map { state != .mystery && order.treats.contains($0) } ?? false
        let eager = allowsPose && (matches || (anticipating == order.id && state == .ready))
        let pastime = allowsPose && !eager && occupied && offering == nil
        let portrait = eager ? order.guest.eager : (pastime ? order.guest.pastime : order.guest.art)
        let customerHeight = height * 0.60
        let ticketHeight = height * 0.40
        Button {
            desk.serve(lane)
        } label: {
            VStack(spacing: 0) {
                if let sale {
                    VStack(spacing: 0) {
                        Painting(sale.letter ? "journal" : "heart", ticketHeight * 0.52)
                        HStack(spacing: 4) {
                            Painting("coin", 20)
                            Text("+\(l.number(sale.coins))").font(.bun(20, .black))
                        }.foregroundStyle(Color.cocoa)
                            .padding(.horizontal, 10).padding(.vertical, 4).enamel(.honey, radius: 17)
                    }
                    .frame(height: ticketHeight)
                    .transition(quiet ? .identity : .scale(scale: 0.65).combined(with: .opacity))
                } else {
                    ticket(order, state: state, missing: missing, pay: pay, height: ticketHeight)
                        .transition(quiet ? .identity : .opacity)
                }
                GeometryReader { proxy in
                    Painting(sale != nil ? order.guest.happy : portrait)
                        .overlay { if pastime { GuestPastime(guest: order.guest) } }
                        .frame(width: proxy.size.width * 0.984, height: customerHeight * 1.22, alignment: .top)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .offset(y: sale == nil || quiet ? 4 : -4)
                        .id(order.id)
                        .transition(quiet ? .identity : .asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                }
                .frame(height: customerHeight)
                .overlay(alignment: .bottom) {
                    if let sale {
                        PaperBag(treats: sale.order.treats, seal: sale.soldCookie, paper: desk.game.wrapping,
                                 size: customerHeight * 0.382)
                            .transition(quiet ? .identity : .asymmetric(
                                insertion: .offset(y: customerHeight * 0.4).combined(with: .opacity),
                                removal: .opacity))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .disabled(sale != nil)
        .buttonStyle(Press())
        .animation(quiet ? nil : .spring(duration: 0.36, bounce: 0.12), value: sale?.order.id)
        .onChange(of: Status(id: order.id, state: state)) { old, next in
            let waited = old.id == next.id && old.state == .preparing
            anticipating = allowsPose && waited && next.state == .ready ? next.id : nil
        }
        .task(id: anticipating) {
            guard let original = anticipating else { return }
            do {
                try await Task.sleep(for: .milliseconds(1650))
                if anticipating == original { anticipating = nil }
            } catch { return }
        }
        .accessibilityRemoveTraits(.isSelected)
        .accessibilityIdentifier("guest.\(lane)")
        .accessibilityLabel(guestLabel(order, state: state, pay: pay, sale: sale))
        .accessibilityHint(state == .needsPrep ? l("Start the missing items", "ابدأ تحضير الأصناف الناقصة") : l(state.action))
    }

    private func guestLabel(_ order: Order, state: TicketState, pay: Int, sale: Sale?) -> String {
        let customer = l(order.guest.name)
        if sale != nil { return l("\(customer) served", "تم تقديم طلب \(customer)") }
        if state == .mystery { return l("\(customer) has a mystery order","طلب غامض من \(customer)") }
        var list = order.treats.map { l($0.name) }.joined(separator: l(", ", "، "))
        if let price = desk.game.cookiePrice(for: order) {
            list += l(", includes your \(price.value)-coin cookie", "، مع بسكويتتك بـ\(l.number(price.value)) عملة")
        }
        let status = l(state.description)
        return l("\(customer), \(list), \(pay) coins. \(status)", "\(customer)، \(list)، \(l.number(pay)) عملة. \(status)")
    }

    private func ticket(_ order: Order, state: TicketState, missing: [Treat], pay: Int, height: CGFloat) -> some View {
        let riddle = state == .mystery
        let ready = state == .ready
        let line: Color = ready ? .mintLeaf : .crust
        return VStack(spacing: 0) {
            if riddle {
                HStack(spacing: 1) {
                    Painting("envelope", height * 0.44)
                    Text(l("?", "؟")).font(.bun(22, .black))
                }.frame(maxHeight: .infinity)
            } else {
                HStack(spacing: order.treats.count == 3 ? 0 : 2) {
                    ForEach(order.treats) { treat in
                        Painting(treat.art)
                            .overlay(alignment: .bottomTrailing) {
                                if order.treats.count > 1 && !missing.isEmpty && !missing.contains(treat) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 13, weight: .heavy)).symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, Color.mintLeaf)
                                }
                            }
                    }
                }.frame(maxHeight: .infinity)
            }
            CoinLabel(value: pay, language: l, size: compact ? 13 : 15)
                .padding(.top, 1)
        }
        .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 17)
        .frame(maxWidth: .infinity, maxHeight: height)
        .frame(height: height)
        .background {
            TicketShape().fill(riddle ? Color.butter : Color.vanilla)
                .shadow(color: Color.cocoa.opacity(0.21), radius: 1, y: 3)
            TicketShape().stroke(line, style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
        }
        .overlay(alignment: .topLeading) {
            if let drawing = desk.game.stall.design, desk.game.cookiePrice(for: order) != nil {
                CookieArt(cookie: drawing)
                    .frame(width: compact ? 22 : 27, height: compact ? 22 : 27)
                    .background(.white, in: .circle)
                    .rotationEffect(.degrees(-8))
                    .shadow(color: .cocoa.opacity(0.3), radius: 1, y: 1)
                    .offset(x: l == .en ? -3 : 3, y: -7)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topTrailing) {
            Group {
                if ready {
                    ReadyCheck().stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        .frame(width: 12, height: 10)
                        .environment(\.layoutDirection, .leftToRight)
                } else if state == .needsPrep {
                    Image(systemName: "plus")
                } else {
                    Image(systemName: riddle ? "questionmark" : "timer")
                }
            }.accessibilityHidden(true)
                .font(.system(size: compact ? 12 : 13, weight: .black))
                .foregroundStyle(ready || state == .needsPrep ? .white : Color.cocoa)
                .frame(width: compact ? 21 : 24, height: compact ? 21 : 24)
                .background(ready ? Color.mintLeaf : state == .needsPrep ? .cherry : .honey, in: .circle)
                .overlay(Circle().stroke(Color.vanilla, lineWidth: 1.5))
                .offset(x: 1, y: -3)
        }
        .padding(.horizontal, compact ? 8 : 9)
    }
}

private struct ReadyCheck: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: .init(x: rect.minX, y: rect.midY))
            p.addLine(to: .init(x: rect.width * 0.39, y: rect.maxY - 1))
            p.addLine(to: .init(x: rect.maxX, y: rect.minY))
        }
    }
}
