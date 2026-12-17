import SwiftUI

struct ChartPage: View {
    let desk: Counter
    let trip: Voyage
    let height: CGFloat
    @State private var trace: ChartTrace
    @State private var issue: String?
    @State private var hintPearl: Bool
    @State private var receipt: VoyageReceipt?
    @State private var departure = Date.distantPast
    @State private var showRules = false
    @State private var dirty = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.quietGame) private var quiet
    @Environment(\.scenePhase) private var phase
    @ScaledMetric(relativeTo: .callout) private var promptHeight: CGFloat = 49
    private var l: Language { desk.l }
    private var port: Harbor { desk.game.port }
    private var clock: Wake { Wake(path: trace.path, side: trace.puzzle.n) }
    private var delivered: Bool { port.completed[trip.id] != nil }
    private var boat: Vessel { port.currentBoat ?? trip.vessel }
    private var bonus: Int { port.foundPearl(trip) || !trace.withPearl ? 0 : trip.bonus }
    private var pay: Int { (delivered ? 0 : trip.pay) + bonus }

    init(desk: Counter, trip: Voyage, height: CGFloat) {
        self.desk = desk
        self.trip = trip
        self.height = height
        let port = desk.game.port
        _trace = State(initialValue: ChartTrace(trip, draft: port.path(for: trip)))
        _hintPearl = State(initialValue: port.completed[trip.id] != nil && !port.foundPearl(trip))
    }

    var body: some View {
        VStack(spacing: height < 680 ? 9 : 12) {
            heading
            if let receipt {
                crossing(receipt)
            } else {
                if type < .xxLarge { prompt }
                ZStack {
                    Lagoon(trace: trace, boat: boat, necklace: port.necklace)
                    ChartControls(trace: trace, language: l, enter: touch, release: saveDraft)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: max(278, height - 320))
                .environment(\.layoutDirection, .leftToRight)
                .padding(.bottom, 2)
                if type >= .xxLarge { prompt }
                if trace.done {
                    WarmButton(title: pay > 0 ? l("Set sail · +\(pay) coins", "أبحر · +\(l.number(pay)) عملة") : l("Set sail", "أبحر"), art: boat.art) {
                        setSail()
                    }.accessibilityIdentifier("sail")
                }
                tools
                if !port.foundPearl(trip) {
                    if !trace.withPearl { pearlHelp }
                    else if !trace.done {
                        HStack(spacing: 8) {
                            Painting("pearl", 30)
                            Text(l("On board · +\(trip.bonus) at the flag", "اللؤلؤة معنا · +\(l.number(trip.bonus)) عند العلم"))
                                .font(.subheadline.weight(.bold))
                        }.frame(minHeight: 47)
                    }
                }
                if let old = port.completed[trip.id] {
                    Text(port.foundPearl(trip)
                         ? l("Best with a pearl · \(old.count - 1) moves", "أفضل مسار مع اللؤلؤة · \(l.number(old.count - 1)) خطوة")
                         : l("Best route · \(old.count - 1) moves", "أفضل مسار · \(l.number(old.count - 1)) خطوة"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.mintLeaf)
                }
                rules
            }
        }
        .onChange(of: phase) { _, value in
            if value != .active { saveDraft() }
            if value == .background, let receipt { arrive(receipt) }
        }
        .onDisappear { saveDraft() }
    }

    private var heading: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 7)) : AnyLayout(HStackLayout(spacing: 9))
        return layout {
            Text(l(trip.title)).font(.title3.weight(.black)).multilineTextAlignment(.leading)
                .accessibilityAddTraits(.isHeader)
            if !type.isAccessibilitySize { Spacer(minLength: 0) }
            if receipt == nil {
                progress
            } else {
                Painting(boat.art, 28)
            }
        }
    }

    private var progress: some View {
        HStack(spacing: 4) {
            Painting("parcel", 28)
            Text(l("\(trace.delivered) / \(trace.puzzle.pairs.count)", "\(l.number(trace.delivered)) من \(l.number(trace.puzzle.pairs.count))"))
                .font(.headline.weight(.heavy)).monospacedDigit()
            if trace.withPearl { Painting("pearl", 28) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l("\(trace.delivered) of \(trace.puzzle.pairs.count) deliveries", "توصيلات \(l.number(trace.delivered)) من \(l.number(trace.puzzle.pairs.count))"))
        .accessibilityValue(trace.withPearl ? l("With pearl", "مع لؤلؤة") : "")
        .accessibilityIdentifier("sea.progress")
    }

    @ViewBuilder private var prompt: some View {
        Text(issue ?? objective).font(.callout.weight(.semibold))
            .foregroundStyle(issue == nil ? Color.cocoa : .cherry)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: type >= .xxLarge ? 0 : promptHeight)
            .accessibilityIdentifier("sea.goal")
    }

    private var objective: String {
        if trace.done {
            return trace.withPearl ? l("All aboard, pearl and all!", "كل الطلبات وصلت واللؤلؤة معنا!") :
                l("Route ready. You can sail now or try for the pearl.", "مسارك جاهز. أبحر الآن أو جرّب طريق اللؤلؤة.")
        }
        let left = trip.deliveries.filter { !trace.path.contains($0.guest) }
        if left.isEmpty { return l("All delivered! Take Nunu to the flag.", "وصلت الطلبات! خذ نونو إلى العلم.") }
        if left.count == 1, let next = left.first {
            let name = l(next.customer.name)
            let food = l(next.food.name).lowercased()
            if trace.path.contains(next.pickup) { return l("Take the \(food) to \(name).", "وصّل \(food) إلى \(name).") }
            if trip == .crumb && trace.path.count == 1 {
                return l("Tap or trace a path from Nunu to the croissant.", "اضغط أو ارسم مسار من نونو إلى الكرواسون.")
            }
            return l("Pick up the \(food) for \(name).", "خذ \(food) لـ\(name).")
        }
        if left.allSatisfy({ trace.path.contains($0.pickup) }) {
            return l("Cargo on board. Visit the waiting friends.", "الطلبات على المركب. مرّ على الأصدقاء.")
        }
        return l("Collect each treat before visiting its guest.", "خذ كل صنف قبل ما تمرّ على صاحبه.")
    }

    private var tools: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 9)) : AnyLayout(HStackLayout(spacing: 9))
        return layout {
            action(l("Undo", "تراجع"), icon: "arrow.uturn.backward", id: "undo", enabled: trace.canUndo) {
                trace.undo()
                changed()
            }
            action(l("Reset", "من جديد"), icon: "arrow.counterclockwise", id: "clear", enabled: trace.path.count > 1) {
                trace.reset()
                changed()
            }
            action(l("Free hint", "تلميح مجاني"), icon: "lightbulb.fill", id: "hint", enabled: !trace.done) {
                hint(pearl: hintPearl)
            }
        }
    }

    private func action(_ label: String, icon: String, id: String, enabled: Bool, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                Text(label).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(enabled ? Color.cocoa : .caramel)
            .frame(maxWidth: .infinity, minHeight: 45)
            .padding(.vertical, type.isAccessibilitySize ? 8 : 0)
            .enamel(enabled ? .butter : .vanilla, radius: 16, depth: enabled ? 2 : 0,
                    line: enabled ? .crust : .caramel)
        }
        .buttonStyle(Press())
        .disabled(!enabled)
        .accessibilityIdentifier("sea.\(id)")
    }

    private var pearlHelp: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            HStack(spacing: 5) {
                Painting("pearl", 33)
                Text(l("+\(trip.bonus) coins", "+\(l.number(trip.bonus)) عملة"))
                    .font(.subheadline.weight(.bold))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(l("Pearl bonus, \(trip.bonus) coins", "مكافأة اللؤلؤة \(l.number(trip.bonus)) عملة"))
            if !type.isAccessibilitySize { Spacer(minLength: 4) }
            Button {
                if trace.done {
                    hintPearl = true
                    hint(pearl: true)
                } else {
                    hintPearl.toggle()
                    desk.feedback(.tap)
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: trace.done ? "lightbulb.fill" : hintPearl ? "checkmark.square.fill" : "square")
                        .font(.title3.weight(.semibold)).foregroundStyle(Color.mintLeaf)
                    Text(trace.done ? l("Hint for the pearl", "دلّني على اللؤلؤة") :
                        l("Include pearl in hints", "تلميحات تمرّ باللؤلؤة"))
                        .font(.subheadline.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                .frame(minHeight: 47)
            }
            .buttonStyle(Press())
            .accessibilityValue(trace.done ? "" : hintPearl ? l("On", "مفعّل") : l("Off", "متوقف"))
            .accessibilityHint(l("Ask for hints that include the pearl. The bonus is paid once on arrival.", "اطلب تلميحات تمرّ باللؤلؤة. مكافأتها مرّة واحدة عند الوصول."))
            .accessibilityIdentifier("sea.pearl")
        }
    }

    private var rules: some View {
        Button { showRules = true } label: {
            HStack(spacing: 7) {
                Painting("lifebuoy", 26)
                Text(l("How to sail", "طريقة الإبحار"))
                Image(systemName: "chevron.forward").accessibilityHidden(true)
            }
            .font(.callout.weight(.bold)).foregroundStyle(Color.mintLeaf)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(Press())
        .accessibilityIdentifier("sea.help")
        .sheet(isPresented: $showRules) {
            SailingGuide(trip: trip, boat: boat, l: l)
                .presentationBackground(Color.vanilla)
                .presentationDetents([.large])
                .presentationCornerRadius(28)
                .environment(\.layoutDirection, l == .en ? .leftToRight : .rightToLeft)
                .environment(\.locale, l.locale)
        }
    }
}

extension ChartPage {
    private func feedback(for reply: ChartTrace.Response) -> String? {
        switch reply {
        case .diagonal: l("Move one square up, down, left or right.", "تحرّك خانة وحدة، فوق أو تحت أو يمين أو يسار.")
        case .reef: l("A reef! Go around the rocks.", "شعاب! لفّ حول الصخور.")
        case .orders: l("Deliver every order before the flag.", "وصّل كل الطلبات قبل العلم.")
        case .pickup(let food): l("Collect the \(l(food.name).lowercased()) first.", "خذ \(l(food.name)) أول شيء.")
        case .crossing: l("You can’t cross your trail. Tap it to go back.", "ما تقدر تقطع مسارك. اضغط عليه للرجوع.")
        case .stuck: l("A dead end. Undo a step or try a hint.", "طريق مسدود. ارجع خطوة أو جرّب تلميح.")
        case .atFlag: l("Your route is ready. Tap Set sail.", "مسارك جاهز. اضغط أبحر.")
        default: nil
        }
    }

    private func touch(_ cell: Int, tapping: Bool) {
        guard receipt == nil else { return }
        let before = trace.current
        let reply = trace.move(to: cell, tapping: tapping)
        guard reply != .ignored else { return }
        issue = feedback(for: reply)
        if before != trace.current {
            record()
            if trace.done { desk.feedback(.perfect) }
            else if trace.current == trace.puzzle.pearl { desk.feedback(.reward) }
            else if trace.puzzle.pairs.contains(where: { $0.guest == trace.current }) { desk.feedback(.serve) }
            else if trace.puzzle.pairs.contains(where: { $0.pickup == trace.current }) { desk.feedback(.bake) }
            else if tapping { desk.feedback(.tap) }
        }
        if voiceOver {
            AccessibilityNotification.Announcement(issue ?? objective).post()
        }
    }

    private func hint(pearl: Bool) {
        let outcome = trace.hint(pearl: pearl)
        changed()
        if case let .back(count) = outcome {
            issue = l("Back \(count) \(count == 1 ? "step" : "steps") to try a new turn. Undo to restore.",
                      "رجعنا \(l.number(count)) خطوة لمسار جديد. اضغط تراجع للاسترجاع.")
            if voiceOver, let issue { AccessibilityNotification.Announcement(issue).post() }
        }
    }

    private func record() {
        if desk.game.recordRoute(trace.path, for: trip) { dirty = true }
    }

    private func saveDraft() {
        guard dirty else { return }
        desk.save()
        dirty = false
    }

    private func changed() {
        issue = nil
        record()
        saveDraft()
        desk.feedback(.tap)
    }

    private func setSail() {
        guard receipt == nil, let landed = desk.game.sail(trip, path: trace.path, now: Counter.now) else { return }
        // Commit the reward before the first frame. Closing or backgrounding
        // during the voyage can skip animation, never a payment or a chapter.
        dirty = false
        desk.save()
        if quiet || voiceOver {
            arrive(landed)
        } else {
            desk.feedback(.visit)
            departure = .now
            receipt = landed
        }
    }

    private func crossing(_ result: VoyageReceipt) -> some View {
        VStack(spacing: 13) {
            Text(l("Under way", "أبحرنا")).font(.callout.weight(.bold))
                .frame(minHeight: 43)
            TimelineView(.animation(minimumInterval: 1 / 60.0, paused: phase != .active)) { timeline in
                Lagoon(trace: trace, boat: boat, necklace: port.necklace, time: timeline.date.timeIntervalSince(departure))
            }
            .frame(maxWidth: max(278, height - 320))
            .aspectRatio(1, contentMode: .fit)
            WarmButton(title: l("Skip sailing", "تخطَّ الإبحار"), shade: .butter) { arrive(result) }
                .accessibilityIdentifier("sea.skip")
        }
        .task(id: result) {
            do { try await Task.sleep(for: .seconds(clock.duration + 0.42)) } catch { return }
            arrive(result)
        }
    }

    private func arrive(_ result: VoyageReceipt) {
        guard desk.page == .voyage(trip) else { return }
        desk.page = .arrival(result)
        desk.feedback(result.trip == .fountain || result.necklace ? .crown : .reward)
    }
}
