import SwiftUI
import UIKit

enum Page: Hashable, Identifiable {
    case shop, journal, recipeBook, till, settings, help, closeDay, welcome, feast, celebration
    case island(District?)
    static var map: Self { .island(nil) }
    case packing(BoxOrder), packed(BoxOrder)
    case front(District, FrontMode)
    case harbor, voyage(Voyage), log(Voyage), arrival(VoyageReceipt), fountain
    case backups, advertising, privacy, noAds
    case cookies, selling, piping(Regular?), keepsake(Regular?, Int)
    case riddle(Int), letter(Regular), recipe(Treat)
    var id: Self { self }
}

enum PlayArea: Equatable {
    case marina, kitchen, bakery
}

struct CounterTip: Equatable {
    let text: String
    var art: String?
    var page: Page = .help
}

@MainActor @Observable
final class Counter {
    var game: Bakery
    var prefs: Preferences
    let ads = BakeryAds()
    let pass = PatronPass()
    private(set) var area: PlayArea = .marina
    let lobby=TeamLobby()
    private(set) var onlineEntrance=false
    private(set) var savedShift: SoloSave?
    var canPreviewPass: Bool { !pass.storeEnabled && ads.sample }
    var adFree: Bool { pass.owned || (canPreviewPass && prefs.previewAdFree == true) }
    var adPermission: Bool { pass.hasCheckedEntitlement && !adFree }
    private var presentedPage: Page?
    var page: Page? {
        get { presentedPage }
        set {
            // Ignore a late animation or another tap after a failed write.
            guard diskStatus == .clean || newValue == nil ||
                  (newValue == .backups && diskStatus.canReplace) else { return }
            presentedPage = newValue
        }
    }
    var tip: CounterTip?
    var sales = [Int: Sale]()
    var attention: Set<Treat> = []
    var away = 0
    var diskStatus: SaveGame.Status
    private(set) var pendingBonus: BakeryBonus?
    private(set) var unsavedKitchen = false
    private var revision: Int
    private var undoSlot: UndoSlot?
    private let file: SaveGame
    private let sound = BakeryAudio()
    var lanternShift = false { didSet { if oldValue != lanternShift { syncSound() } } }
    private var hintTask: Task<Void, Never>?
    private var foreground = false
    var l: Language { area == .bakery ? prefs.language : .en }
    var relaxed: Bool {
        prefs.relaxedTiming == true || UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
    }
    var timingTip: String {
        relaxed ? l("Tap the plate again for a tip", "اضغط على الطبق مرة ثانية لمكافأة") :
            l("Tap the plate as the line hits ★", "اضغط على الطبق عندما يصل الخط إلى ★")
    }
    static var now: TimeInterval { Date.now.timeIntervalSince1970 }

    init(file: SaveGame) {
        self.file = file
        let (state, status) = file.load(now: Self.now)
        self.game = state.bakery
        self.prefs = state.preferences
        self.revision = state.revision
        self.diskStatus = status
        self.undoSlot = file.undoSelection(for: state, status: status)
        self.savedShift = state.usableShift
        #if DEBUG
        let process = ProcessInfo.processInfo
        if !process.arguments.contains("-home") &&
            (process.arguments.contains("-uitest") || process.environment["XCTestConfigurationFilePath"] != nil) {
            area = .bakery
        }
        #endif
    }

    func go(_ next: PlayArea,online:Bool=false) {
        guard diskStatus == .clean, !ads.takingOver, !pass.busy else { return }
        clearTip()
        page = nil
        onlineEntrance=online && next == .kitchen
        area = next
        feedback(.flip)
        syncSound()
        if next == .bakery { resumeSheets() }
    }

    private func writeFailed() {
        diskStatus = .unavailable
        if page != .backups { page = nil }
        syncSound()
    }

    func save() {
        guard !diskStatus.protectsFiles && diskStatus != .recovered else { return }
        do {
            try file.save(SavedGame(bakery: game, preferences: prefs,
                                    revision: revision + 1, undoSlot: undoSlot, savedShift: savedShift))
            revision += 1
            pendingBonus = nil
            unsavedKitchen = false
            if diskStatus == .unavailable {
                diskStatus = .clean
                syncSound()
                resumeSheets()
            }
        } catch { writeFailed() }
    }

    /// A storage error keeps the credited state in memory and presents
    /// recovery instead of confirming a reward which could be lost on quit.
    @discardableResult
    func deposit(_ bonus: BakeryBonus) -> Bool {
        guard diskStatus == .clean || diskStatus == .unavailable,
              game.redeem(bonus) else { return false }
        pendingBonus = bonus
        save()
        return diskStatus == .clean
    }

    /// Same rotating save as the earnings. Never store a separate receipt
    /// that could independently restore the final seconds of a paid shift.
    func keepShift(_ bookmark: SoloSave?) {
        guard diskStatus == .clean || diskStatus == .unavailable,
              savedShift != bookmark else {return}
        savedShift = bookmark
        if diskStatus == .clean {save()}
    }

    @discardableResult
    func finishKitchen(_ receipt:KitchenReceipt, played:Int) -> Bool {
        // A partner can confirm a finished round after a background
        // write fails. Hold that receipt in memory for the same retry
        // path as a failure during the actual award write.
        guard diskStatus == .clean || diskStatus == .unavailable,
              game.credit(receipt) else {return false}
        if receipt.team != true {savedShift = nil}
        unsavedKitchen = true
        save()
        ads.recordShift(receipt,seconds:played)
        return diskStatus == .clean
    }

    @discardableResult
    func claimKitchen(_ receipt:KitchenReceipt) -> Bool {
        guard diskStatus == .clean || diskStatus == .unavailable, game.extraTips(for:receipt) else {return false}
        unsavedKitchen = true
        save()
        return diskStatus == .clean
    }

    func reset() {
        guard diskStatus.canReplace else { return }
        do {
            try replace(with: Bakery(now: Self.now), undo: nil)
            for slot in UndoSlot.allCases { try file.forgetPrevious(at: slot) }
        } catch {
            if diskStatus != .damaged { writeFailed() }
        }
    }

    func previousBakery() -> BakeryBackup? {
        undoSlot.flatMap { file.previousBakery(at: $0) }
    }

    func restore(_ backup: BakeryBackup) throws {
        guard diskStatus.canReplace else { throw CocoaError(.fileReadUnknown) }
        var incoming = try BakeryBackup(backup.bakery).bakery
        incoming.settle(now: Self.now)
        if diskStatus == .damaged {
            try replace(with: incoming, undo: undoSlot)
        } else {
            let before = undoSlot
            let staging = before?.next ?? .primary
            try file.keepPrevious(game, at: staging)
            do {
                try replace(with: incoming, undo: staging)
            } catch {
                // The save still points at the old undo. No rewrite is
                // needed to recover that file, even on a completely full disk.
                try? file.forgetPrevious(at: staging)
                throw error
            }
            // Wait for both rotating saves before retiring the older undo.
            if diskStatus == .clean, let before { try? file.forgetPrevious(at: before) }
        }
        say(l("Bakery restored", "استعدنا المخبز"), "shop", target: .backups)
    }

    private func replace(with next: Bakery, undo: UndoSlot?) throws {
        try file.save(SavedGame(bakery: next, preferences: prefs,
                                revision: revision + 1, undoSlot: undo))
        revision += 1
        undoSlot = undo
        savedShift = nil
        game = next
        // A restored bakery owns a different record book. An old kitchen
        // may resume after a retry but never after the user replaces it.
        if area == .kitchen { area = .marina }
        pendingBonus = nil
        unsavedKitchen = false
        ads.resetBreaks(served: next.served)
        sales = [:]
        away = 0
        clearTip()
        page = nil
        diskStatus = .clean
        save()
        syncSound()
    }

    func resumeSheets() {
        guard area == .bakery, diskStatus == .clean, page == nil else { return }
        if away > 0 { page = .welcome }
        else if game.awaitingChoice { page = .closeDay }
    }

    func retryStorage() {
        switch diskStatus {
        case .damaged, .clean: return
        case .cannotRead, .newerVersion:
            let (state, status) = file.load(now: Self.now)
            diskStatus = status
            guard !status.protectsFiles else { return }
            game = state.bakery
            prefs = state.preferences
            revision = state.revision
            undoSlot = file.undoSelection(for: state, status: status)
            savedShift = state.usableShift
        case .recovered, .unavailable:
            diskStatus = .clean
        }
        syncSound()
        if foreground { settleReturn() }
        save()
        resumeSheets()
    }

    private func settleReturn() {
        let previous = game.paidThrough
        let now = Self.now
        let income = game.settle(now: now)
        if income > 0 && now - previous >= 120 { away += income }
    }

    func setActive(_ active: Bool) {
        guard active != foreground else { return }
        foreground = active
        syncSound()
        guard !diskStatus.protectsFiles else { return }
        if active { settleReturn() }
        save()
        if active { resumeSheets() }
    }

    func syncSound() {
        var play = foreground && diskStatus == .clean
        #if targetEnvironment(simulator)
        // Silent screenshot capture never changes the player's sound settings.
        if ProcessInfo.processInfo.environment["HONEYDUNE_HEADLESS"] == "1" { play = false }
        #endif
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-quiet") ||
            ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { play = false }
        #endif
        ads.setMuted(!play || !prefs.effects)
        let theme: BakeryAudio.Score
        switch area {
        case .marina: theme = .morning
        case .kitchen: theme = lanternShift ? .lanterns : .market
        case .bakery: theme = game.district == .palace || game.district == .mountain ? .evening : .morning
        }
        sound.configure(music: prefs.music, effects: prefs.effects, active: play && !ads.takingOver, theme: theme)
    }

    func feedback(_ cue: BakeryAudio.Cue) {
        sound.play(cue)
        guard prefs.haptics else { return }
        switch cue {
        case .serve, .perfect, .buy, .reward, .crown:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .tap, .bake, .flip, .visit:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
        case .trio, .chain: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .end, .hurry: UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.56)
        case .dash, .pickup, .caught: UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
        case .ready, .order, .sizzle, .chop: break
        }
    }

    // Idle counters with no batches or paid team need no polling at all.
    var nextDeadline: TimeInterval? {
        guard foreground, diskStatus == .clean else { return nil }
        let finish = game.plates.compactMap { $0.batch?.finish }.min()
        if game.passiveRate > 0 { return min(finish ?? .infinity, game.paidThrough + 60) }
        return finish
    }

    func awaitDeadline(_ date: TimeInterval?) async {
        guard let date else { return }
        while !Task.isCancelled, foreground {
            let delay = date - Self.now
            if delay <= 0 || delay > 61 {
                tick(clockChanged: delay > 61)
                return
            }
            do { try await Task.sleep(for: .seconds(delay + 0.004)) }
            catch { return }
        }
    }

    func tick(clockChanged: Bool = false) {
        guard foreground, diskStatus == .clean else { return }
        let now = Self.now
        let finish = game.plates.contains { item in
            guard let batch = item.batch else { return false }
            return batch.finish <= now || batch.start > now + 1
        }
        guard finish || clockChanged || now - game.paidThrough >= 60 else { return }
        game.settle(now: now)
        if finish && page == nil && area == .bakery { feedback(.ready) }
        save()
    }

    func clearTip() {
        hintTask?.cancel()
        attention = []
        tip = nil
    }

    func say(_ text: String, _ art: String? = nil, highlight: [Treat] = [], target: Page = .help) {
        clearTip()
        tip = CounterTip(text: text, art: art, page: target)
        attention = Set(highlight)
        // A receipt, letter or new storefront is actionable. Give people
        // time to read it and reach it. The next interaction clears it.
        if target != .help, UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning { return }
        let duration = target == .help ? 2.8 : 6.5
        hintTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            self?.tip = nil
            self?.attention = []
        }
    }

    func open(_ screen: Page) {
        if area == .bakery && game.awaitingChoice && screen != .closeDay && screen != .welcome && screen != .backups {
            page = .closeDay
            return
        }
        clearTip()
        feedback(.flip)
        page = screen
    }

    func dismissPage() {
        if page == .welcome { away = 0 }
        if case .front(let place, .opening) = page { announce(place) }
        page = nil
        feedback(.tap)
    }

    func bake(_ food: Treat) {
        guard diskStatus == .clean else { return }
        guard !game.awaitingChoice else { open(.closeDay); return }
        let now = Self.now
        if !game.known(food) { open(.recipe(food)); return }
        if let batch = game.plates[food.id].batch {
            let reward = game.collectPerfect(food, now: now, relaxed: relaxed)
            if reward > 0 {
                feedback(.perfect)
                if game.district == .mountain {
                    say(l("Double tip · +\(reward) coins", "مكافأة مضاعفة · \(l.number(reward))+"), "star")
                } else {
                    say(l("Perfect! +\(l.number(reward)) coins", "توقيت مثالي! +\(l.number(reward)) عملات"), "star")
                }
                save()
            } else if batch.finish <= now {
                tick()
            } else {
                feedback(.tap)
                say(timingTip, "star", highlight: [food])
            }
            return
        }
        if game.start(food, now: now) {
            feedback(.bake)
            save()
            say(timingTip, "star", highlight: [food])
        } else {
            feedback(.tap)
            say(l("Full plate! Serve a guest", "الطبق ممتلئ، قدّم طلبًا"), "plate")
        }
    }

    @discardableResult
    func prepareIfNeeded(_ order: Order, now: TimeInterval) -> Bool {
        let missing = game.missing(order)
        if !missing.isEmpty {
            var started = false
            for food in missing where game.start(food, now: now) { started = true }
            feedback(started ? .bake : .tap)
            say(started ? timingTip :
                l("Almost ready · no rush", "الطلب قيد التحضير"), missing[0].art, highlight: missing)
            save()
            return true
        }
        return false
    }

    func serve(_ lane: Int) {
        guard diskStatus == .clean else { return }
        guard game.orders.indices.contains(lane), sales[lane] == nil else { return }
        guard !game.awaitingChoice else { open(.closeDay); return }
        let order = game.orders[lane]
        if order.isRiddle && !order.answered { open(.riddle(lane)); return }
        let now = Self.now
        game.settle(now: now)
        if prepareIfNeeded(order, now: now) { return }
        let rating = game.stars(at: game.district).count
        guard let sale = game.serve(order, now: now) else { return }
        clearTip()
        sales[lane] = sale
        let stars = game.stars(at: game.district)
        let star = stars.count > rating
        if sale.letter {
            say(l("A letter from \(l(order.guest.name))!", "رسالة من \(l(order.guest.name))!"), "envelope", target: .letter(order.guest))
        } else if star {
            let piece = game.district.prize
            say(stars.complete ? l("You earned the \(l(piece.title).lowercased())!", "حصلت على \(l(piece.title))!") :
                   l("A new shop star!", "نجمة جديدة لفرعك!"),
                stars.complete ? piece.art : "star", target: .front(game.district, .shop))
        } else if sale.cookiePrice != nil && game.stall.stock == 0 {
            say(l("Cookies sold out · Bake more", "نفد البسكويت · اخبز المزيد"), "biscuit", target: .selling)
        } else if let receipt = game.slips.last, receipt.houseBonus > 0 {
            let source = l(receipt.district.bonusName), value = l.number(receipt.houseBonus)
            say(l("\(source) included · +\(value)", "\(source) ضمن الطلب · \(value)+"),
                receipt.district.specialty.art, target: .till)
        } else if let price = sale.cookiePrice {
            say(l("Cookie included · +\(price.value)", "يشمل البسكويت · \(l.number(price.value))+"), "biscuit", target: .selling)
        } else if game.shopfront(game.district).friend == order.guest {
            say(l("Friend tip included · +5", "بما فيها مكافأة الصديق · ٥+"), "heart", target: .front(game.district, .shop))
        }
        feedback(sale.letter || star ? .reward : .serve)
        save()
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(900))
            guard let self, sales[lane] == sale else { return }
            sales[lane] = nil
            if game.awaitingChoice && page == nil { resumeSheets() }
        }
    }

    func startSelling(at price: CookiePrice) {
        guard diskStatus == .clean else { return }
        let baking = game.stall.stock == 0
        guard baking ? game.stockCookies(at: price) : game.reprice(price) else { return }
        feedback(baking ? .bake : .tap)
        save()
        page = nil
        say(l("Now selling · \(price.value) per cookie", "سعر البسكويتة الآن \(l.number(price.value))"), "biscuit", target: .selling)
    }

    func purchase(_ upgrade: Upgrade) {
        guard diskStatus == .clean else { return }
        if upgrade.decor && game.level(upgrade) == 1 {
            if game.decorations.contains(upgrade) { game.decorations.remove(upgrade) }
            else { game.decorations.insert(upgrade) }
            feedback(.tap)
        } else {
            guard game.buy(upgrade, now: Self.now) else { return }
            feedback(.buy)
        }
        save()
    }

    func learn(_ food: Treat) {
        guard diskStatus == .clean else { return }
        guard game.learn(food) else { return }
        feedback(.buy)
        page = nil
        say(l("Now serving \(l(food.name).lowercased())", "أضفنا \(l(food.name)) إلى القائمة"), food.art, highlight: [food])
        save()
    }

    func travel(_ district: District) {
        guard diskStatus == .clean else { return }
        let opening = district == game.nextStop
        guard game.travel(to: district, now: Self.now) else { return }
        sales = [:]
        feedback(.visit)
        syncSound()
        if opening {
            clearTip()
            page = .front(district, .opening)
        } else {
            page = nil
            announce(district)
        }
        save()
    }

    private func announce(_ district: District) {
        say(l(district.benefit), district.specialty.art)
    }

    func tomorrow(_ offer: Special, afterBreak: Bool = false) {
        guard diskStatus == .clean, !ads.takingOver, game.awaitingChoice, game.dailyOptions.contains(offer) else { return }
        if afterBreak {
            let day = game.day
            ads.betweenShifts(game: game) { [weak self] in
                guard let self, self.game.day == day else { return }
                self.tomorrow(offer)
            }
            return
        }
        guard game.newDay(offer) else { return }
        page = nil
        feedback(.reward)
        say(l(offer.benefit), offer.art)
        save()
    }

    func celebrate() {
        guard diskStatus == .clean else { return }
        guard game.feast(now: Self.now) else { return }
        feedback(.crown)
        page = .celebration
        save()
    }

    var guide: CounterTip {
        let b = game
        if b.awaitingChoice { return .init(text: l("Close for the day", "اختم اليوم"), art: "parcel", page: .closeDay) }
        if let tip { return tip }
        if b.feastReady { return .init(text: l("Host the royal picnic", "جهّز النزهة الملكية"), art: "basket", page: .feast) }
        if b.served == 0 { return .init(text: l("Tap a guest to serve", "اضغط على زبون لتقديم طلبه"), art: "heart") }
        if b.batches == 0 && b.plates.contains(where: { $0.batch != nil }) {
            return .init(text: timingTip, art: "star")
        }
        if b.batches == 0 && b.orders.indices.contains(where: { sales[$0] == nil && b.state(of: b.orders[$0]) == .needsPrep }) {
            return .init(text: l("Tap a red + to start an order", "اضغط علامة الجمع الحمراء للتحضير"), art: "toque")
        }
        if b.batches == 0 { return .init(text: l("Tap a plate to make more", "اضغط على طبق لتحضّر المزيد"), art: "toque") }
        if let index = b.orders.indices.first(where: { b.orders[$0].isRiddle && !b.orders[$0].answered && sales[$0] == nil }) {
            return .init(text: l("Read the mystery order", "اقرأ تلميح الطلب"), art: "envelope", page: .riddle(index))
        }
        if let next = b.nextStop, b.canOpen(next) {
            return .init(text: l("Open \(l(next.name))", "افتح \(l(next.name))"), art: "map", page: .map)
        }
        if b.unlocked < 6, let next = Treat(rawValue: b.unlocked), b.coins >= next.cost {
            return .init(text: l("Learn the \(l(next.name).lowercased()) recipe", "تعلّم وصفة \(l(next.name))"), art: next.art, page: .recipe(next))
        }
        if let guest = b.openRequests.first, !b.unread.contains(guest), b.dayServed == 0 {
            return .init(text: l("A cookie for \(l(guest.name))", "بسكويتة لـ\(l(guest.name))"), art: "biscuit", page: .piping(guest))
        }
        if b.stand == nil && b.day >= 2 && b.dayServed == 1 {
            let drawn = b.album.signature != nil
            return .init(text: drawn ? l("Sell your own cookie", "بع بسكويتتك") : l("Draw a cookie to sell", "ارسم بسكويتة لبيعها"),
                         art: "biscuit", page: drawn ? .selling : .piping(nil))
        }
        if b.crowned && b.dayServed % 5 == 2, !b.port.seenFountain {
            let boat = b.port.nextBoat ?? b.port.currentBoat ?? .lemon
            return .init(text: l("Sail with Nunu", "أبحر مع نونو"), art: boat.art, page: .harbor)
        }
        if b.crowned && b.dayServed.isMultiple(of: 5), let site = District.allCases.first(where: { !b.stars(at: $0).complete }) {
            return .init(text: l("Shop stars · \(l(site.name))", "نجوم فرع \(l(site.name))"), art: "star", page: .front(site, .shop))
        }
        if b.dayServed + 1 == b.dayGoal {
            return .init(text: l("Last order of the day", "آخر طلب اليوم"), art: "star")
        }
        if b.unlocked == 6 && b.dayServed % 4 == 1 {
            return .init(text: l(b.district.benefit), art: b.district.specialty.art)
        }
        if let offer = b.special { return .init(text: l(offer.benefit), art: offer.art) }
        return .init(text: l("\(l.number(b.dayGoal - b.dayServed)) orders left today", "طلبات اليوم المتبقية \(l.number(b.dayGoal - b.dayServed))"), art: "star")
    }
}
