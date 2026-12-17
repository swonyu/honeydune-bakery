import SwiftUI

extension Cookie {
    // The sample above the work table is drawn by the same tool as the player.
    static let sample: Cookie = {
        var c = Cookie()
        c.stamp(.heart, in: .berry)
        c.ribbons.append(Ribbon(color: .vanilla, points: [Crumb(0.385, 0.441), Crumb(0.475, 0.54), Crumb(0.606, 0.404)]))
        for p in [Crumb(0.255, 0.694), Crumb(0.74, 0.693), Crumb(0.5, 0.18)] {
            c.ribbons.append(Ribbon(color: .mint, points: [p]))
        }
        return c
    }()
}

struct CookieShelf: View {
    let desk: Counter
    private var l: Language { desk.l }

    var body: some View {
        let book = desk.game.album
        let sign = book.draft(for: nil) ?? book.signature
        VStack(spacing: 10) {
            ZStack {
                Color.white.opacity(0.5)
                Tablecloth()
                CookieArt(cookie: sign ?? .sample)
                    .padding(10)
                    .shadow(color: .cocoa.opacity(0.28), radius: 3, y: 5)
                    .rotationEffect(.degrees(-7))
            }
            .frame(height: desk.game.canOffer(.counter) ? 142 : 164)
            .clipShape(.rect(cornerRadius: 19))
            Text(l("Your bakery cookie", "بسكويت مخبزك")).font(.title2.weight(.black))
            Text(desk.game.day == 1 ?
                 l("Draw your shop sign. From Day 2, sell cookies with your design.", "ارسم لافتة المخبز. من اليوم الثاني تقدر تبيع بسكويت برسمتك.") :
                 l("Your drawing goes on the shop sign, your receipts and the next batch of cookies.", "رسمتك على اللافتة والفواتير ودفعة البسكويت الجاية."))
                .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
            WarmButton(title: book.draft(for: nil) != nil ? l("Continue drawing","أكمل الرسم") :
                        sign == nil ? l("Design my cookie","صمّم بسكويتتي") : l("Edit my cookie","عدّل بسكويتتي")) {
                desk.open(.piping(nil))
            }.accessibilityIdentifier("draw.sign")
            if desk.game.canOffer(.counter) {
                let tray = desk.game.stall
                WarmButton(title: tray.stock == 0 ? l("Sell my cookies", "بيع البسكويت") :
                    l("Change price · \(tray.stock) left", "غيّر السعر · المتبقي \(l.number(tray.stock))"), art: "coin", shade: .honey) {
                    desk.open(.selling)
                }.accessibilityIdentifier("tin.open")
            }
        }
        HStack {
            Text(l("Cookie requests", "طلبات البسكويت")).font(.title3.weight(.heavy)).accessibilityAddTraits(.isHeader)
            Spacer()
            Text("\(l.number(book.gifts)) / \(l.number(Regular.allCases.count))").font(.headline.monospacedDigit())
        }
        if desk.game.letters.isEmpty {
            ItemRow(art: "envelope", title: l("From day 2", "من اليوم الثاني"),
                    subtitle: l("Serve a mystery order to get a letter. Each regular asks for a different cookie.", "قدّم طلبًا غامضًا لتحصل على رسالة. لكل زبون رسمة بسكويت مختلفة."))
        } else {
            let given = Regular.allCases.filter { book.cookie(for: $0) != nil }
            ForEach(desk.game.openRequests + given) { guest in
                request(guest, book)
            }
        }
        WarmButton(title: l("Read letters", "اقرأ الرسائل"), art: "journal", shade: .butter) { desk.open(.journal) }
            .accessibilityIdentifier("go.letters")
    }

    private func request(_ guest: Regular, _ book: CookieBook) -> some View {
        let completed = book.cookie(for: guest)
        let drawing = book.draft(for: guest) ?? completed
        let status = book.draft(for: guest) != nil ? l("Continue", "متابعة") :
            completed == nil ? l("Decorate", "تزيين") : l("Gift sent", "تم الإهداء")
        let title = l("\(l(guest.name))’s \(l(guest.pattern.name).lowercased())", "\(l(guest.pattern.name)) لـ\(l(guest.name))")
        return Button {
            desk.open(.piping(guest))
        } label: {
            HStack(spacing: 12) {
                if let drawing {
                    CookieArt(cookie: drawing).frame(width: 65, height: 65)
                } else {
                    Painting(guest.art, 65)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline.weight(.heavy))
                    if completed == nil {
                        CoinLabel(value: guest.commission, language: l, size: 16)
                    }
                    Text(status).font(.subheadline.weight(.semibold)).foregroundStyle(Color.mintLeaf)
                }
                Spacer(minLength: 1)
                Image(systemName: "chevron.forward").font(.headline)
            }
            .multilineTextAlignment(.leading).padding(11).enamel(completed == nil ? .butter : .vanilla, radius: 18, depth: 2)
        }
        .buttonStyle(Press()).accessibilityIdentifier("draw.\(guest.id)")
    }
}

struct CookieStudio: View {
    let desk: Counter
    let guest: Regular?
    let diameter: CGFloat
    @State private var design: Cookie
    @State private var history = [Cookie]()
    @State private var color: Icing
    @State private var drawing = false
    @State private var marks: [Bool] = []
    @State private var hasNoRoom = false
    @Environment(\.dynamicTypeSize) private var type
    private var l: Language { desk.l }

    init(desk: Counter, guest: Regular?, diameter: CGFloat) {
        self.desk = desk
        self.guest = guest
        self.diameter = diameter
        let book = desk.game.album
        let initial = book.draft(for: guest) ?? book.cookie(for: guest) ?? Cookie()
        _design = State(initialValue: initial)
        _color = State(initialValue: initial.ribbons.last?.color ?? .berry)
        if let guest { _marks = State(initialValue: initial.marks(guest.pattern)) }
    }

    private var enough: Bool {
        guard !design.isBlank else { return false }
        return guest == nil || (!marks.isEmpty && marks.filter { $0 }.count * 10 >= marks.count * 7)
    }

    var body: some View {
        VStack(spacing: diameter < 256 ? 9 : 14) {
            if let guest {
                HStack(spacing: 9) {
                    Painting(guest.art, 64)
                    Text(l(guest.wish)).font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            instruction
            surface
            palette
            controls
            WarmButton(title: finishLabel, art: guest != nil && desk.game.album.cookie(for: guest) == nil ? "coin" : nil) {
                guard let reward = desk.game.deliver(design, for: guest) else { return }
                desk.save()
                desk.feedback(.reward)
                desk.page = .keepsake(guest, reward)
            }
            .disabled(!enough || drawing)
            .accessibilityIdentifier("deliver")
            if hasNoRoom || design.isFull {
                Text(l("Out of icing. Undo your last change or clear all the icing.", "خلصت الكريمة. تراجع عن آخر تعديل أو امسح الكريمة كلها."))
                    .font(.subheadline).foregroundStyle(Color.cherry).multilineTextAlignment(.center)
            }
            Text(l("Drafts save on this device.", "تُحفظ المسودات على هذا الجهاز."))
                .font(.footnote).foregroundStyle(Color.caramel)
        }
    }

    private var finishLabel: String {
        if let guest {
            if desk.game.album.cookie(for: guest) != nil { return l("Save changes","حفظ التعديلات") }
            return l("Give to \(l(guest.name))  ·  +\(guest.commission)", "أهدها إلى \(l(guest.name))  ·  +\(l.number(guest.commission))")
        }
        return l("Put on my shop sign", "ضعها على لافتة المخبز")
    }

    @ViewBuilder private var instruction: some View {
        if guest != nil {
            let count = marks.filter { $0 }.count
            let needed = (marks.count * 7 + 9) / 10
            Text(enough ? l("Ready to gift!", "جاهزة للإهداء!") :
                 l("Trace the dots  ·  \(count)/\(needed)", "تتبّع النقاط  ·  \(l.number(count))/\(l.number(needed))"))
                .font(.headline.weight(.heavy)).monospacedDigit().foregroundStyle(Color.mintLeaf)
                .accessibilityIdentifier("coverage")
        } else {
            Text(l("Draw with your finger or try a stencil.", "ارسم بإصبعك أو جرّب قالبًا."))
                .font(.subheadline.weight(.bold)).multilineTextAlignment(.center)
        }
    }

    private var surface: some View {
        let limit = design.isFull ? 0 : Cookie.maxPoints - design.pointCount
        return ZStack {
            Tablecloth()
            CookieArt(cookie: design, guide: enough ? nil : guest?.pattern, marks: marks)
                .shadow(color: .cocoa.opacity(0.32), radius: 2, y: 4)
                .overlay {
                    LiveIcing(color: color, limit: limit, drawing: $drawing) { line in
                        var next = design
                        next.ribbons.append(line)
                        apply(next)
                    }
                }
                .frame(maxWidth: diameter, maxHeight: diameter)
        }
        .padding(.vertical, 3)
        .frame(height: diameter + 12)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("cookie")
        .accessibilityLabel(l("Cookie canvas","مساحة الرسم"))
        .accessibilityValue(l("\(design.ribbons.count) \(design.ribbons.count == 1 ? "stroke" : "strokes"). \(l(color.name)) icing", "\(l.number(design.ribbons.count)) خطوط. كريمة \(l(color.name))"))
        .accessibilityHint(l("Use the stencil button to add a design without drawing.", "استخدم زر القالب لإضافة رسمة جاهزة."))
    }

    private var palette: some View {
        HStack(spacing: 5) {
            ForEach(Icing.allCases) { flavor in
                Button {
                    color = flavor
                    desk.feedback(.tap)
                } label: {
                    ZStack {
                        Circle().fill(flavor.edge).offset(y: 3)
                        Circle().fill(flavor.shade).strokeBorder(flavor.edge, lineWidth: 1.5)
                        Capsule().fill(.white.opacity(0.56)).frame(width: 12, height: 4).rotationEffect(.degrees(-28)).offset(x: -6, y: -11)
                        if color == flavor {
                            Image(systemName: "checkmark").font(.system(size: 18, weight: .black))
                                .foregroundStyle(flavor == .blueberry || flavor == .cocoa ? .white : Color.cocoa)
                            Circle().strokeBorder(.white, lineWidth: 2).padding(2.5)
                        }
                    }
                    .frame(width: 39, height: 39)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .contentShape(.rect)
                }
                .buttonStyle(Press())
                .accessibilityLabel(l(flavor.name))
                .accessibilityAddTraits(color == flavor ? .isSelected : [])
                .accessibilityIdentifier("icing.\(flavor.id)")
            }
        }
        .padding(.horizontal, 4)
    }

    private var controls: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 9)) : AnyLayout(HStackLayout(spacing: 9))
        return layout {
            HStack(spacing: 10) {
                Ornament(symbol: "arrow.uturn.backward", label: l("Undo", "تراجع")) { undo() }
                    .disabled(history.isEmpty).opacity(history.isEmpty ? 0.52 : 1)
                    .accessibilityIdentifier("undo")
                Ornament(symbol: "eraser.fill", label: l("Clear all icing", "امسح كل الكريمة")) { apply(Cookie()) }
                    .disabled(design.isBlank).opacity(design.isBlank ? 0.52 : 1)
                    .accessibilityIdentifier("clear")
            }
            if let guest {
                Button { stamp(guest.pattern) } label: { stencil }
                    .buttonStyle(Press()).accessibilityIdentifier("stencil")
            } else {
                Menu {
                    ForEach(CookiePattern.allCases) { pattern in
                        Button(l(pattern.name)) { stamp(pattern) }.accessibilityIdentifier("pattern.\(pattern.id)")
                    }
                } label: { stencil }
                .accessibilityIdentifier("stencil")
            }
        }
        .disabled(drawing)
    }

    private var stencil: some View {
        Label(l("Use stencil", "استخدم قالبًا"), systemImage: "seal")
            .font(.subheadline.weight(.heavy)).foregroundStyle(Color.cocoa)
            .frame(maxWidth: .infinity, minHeight: 44).padding(.horizontal, 4)
            .enamel(.butter, radius: 16, depth: 2)
    }

    private func stamp(_ pattern: CookiePattern) {
        var next = design
        guard next.stamp(pattern, in: color) else { hasNoRoom = true; return }
        apply(next)
    }

    private func undo() {
        guard let last = history.popLast() else { return }
        apply(last, remember: false)
    }

    private func apply(_ next: Cookie, remember: Bool = true) {
        guard desk.game.keepDraft(next, for: guest) else { return }
        if remember {
            history.append(design)
            if history.count > 24 { history.removeFirst() }
        }
        let wasReady = enough
        design = next
        if let guest { marks = design.marks(guest.pattern) }
        hasNoRoom = false
        desk.feedback(guest != nil && !wasReady && enough ? .perfect : .tap)
        desk.save()
    }
}

struct FinishedCookie: View {
    let desk: Counter
    let guest: Regular?
    let reward: Int

    var body: some View {
        let l = desk.l
        let book = desk.game.album
        if let cookie = book.cookie(for: guest) {
            ZStack {
                Tablecloth()
                CookieArt(cookie: cookie).padding(12)
                    .shadow(color: .cocoa.opacity(0.32), radius: 3, y: 6)
                if let guest {
                    Painting(guest.happy, 88)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }.frame(height: 252)
        }
        if let guest {
            Text(l(guest.thanks)).font(.title3.weight(.bold)).multilineTextAlignment(.center)
            Text(l(guest.name)).font(.headline).foregroundStyle(Color.mintLeaf)
            if reward > 0 { CoinLabel(value: reward, language: l, size: 29) }
        } else {
            Text(l("Look for your cookie on the sign above the counter and on your next receipt.", "بتلقى بسكويتتك على لافتة المخبز وفاتورتك الجاية."))
                .multilineTextAlignment(.center).font(.headline)
        }
        if guest == nil && desk.game.canOffer(.counter) {
            WarmButton(title: desk.game.stall.stock > 0 ? l("View my cookies", "عرض البسكويت") : l("Sell my cookies", "بيع البسكويت"),
                       art: "coin", shade: .honey) {
                desk.open(.selling)
            }.accessibilityIdentifier("tin.open")
        }
        WarmButton(title: l("Back to the counter", "العودة للمخبز")) { desk.dismissPage() }
            .accessibilityIdentifier("cookie.done")
        WarmButton(title: l("Cookie tin", "علبة البسكويت"), art: "biscuit", shade: .butter) { desk.open(.cookies) }
            .accessibilityIdentifier("cookie.tin")
        if let cookie = book.cookie(for: guest) {
            SharePostcard(scene: .cookie(cookie, guest), l: l)
        }
    }
}

