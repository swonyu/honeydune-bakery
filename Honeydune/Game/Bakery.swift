import Foundation

struct Order: Codable, Equatable, Identifiable {
    let id: Int
    let guest: Regular
    let treats: [Treat]
    var isRiddle = false
    var answered = false

    var choices: [Treat] {
        let answer = guest.favorite
        // Begin with a plausible alternative so a drink clue still needs to be read.
        let base: [Treat] = [.croissant, .milk, .roll, .karak]
        let similar = base.filter { $0 != answer && $0.drink == answer.drink }
        let others = base.filter { $0.drink != answer.drink }
        var choices = [similar[id % similar.count], others[(id / 3) % others.count]]
        choices.insert(answer, at: (id + guest.id) % 3)
        return choices
    }
}

struct Batch: Codable, Equatable {
    let start: TimeInterval
    let duration: TimeInterval
    let quantity: Int
    var finish: TimeInterval { start + duration }
    static let gold = 0.56...0.85
    func fraction(_ now: TimeInterval) -> Double { max(0, min(1, (now - start) / duration)) }
}

struct Plate: Codable, Equatable {
    var stock = 0
    var batch: Batch?
}

struct Sale: Equatable {
    let order: Order
    let coins: Int
    let letter: Bool
    let completedDay: Bool
    let cookiePrice: CookiePrice?
    let soldCookie: Cookie?
}

struct PicnicRecord: Codable, Equatable {
    let day: Int
    let orders: Int
    let sign: Cookie?
    let name: String?

    init(bakery: Bakery) {
        day = bakery.day
        orders = bakery.served
        sign = bakery.album.signature
        name = bakery.street?.name
    }
}

struct Bakery: Codable, Equatable {
    static let awayLimit = 240
    var coins = 25
    var earned = 0
    var day = 1
    var dayServed = 0
    var dayIncome = 0
    var dayPerfect = 0
    var dayGoal = 8
    var special: Special?
    var served = 0
    var perfect = 0
    var batches = 0
    var branches = 1
    var district: District = .palm
    var localServed = [Int](repeating: 0, count: District.allCases.count)
    var unlocked = 4
    var levels = [Int](repeating: 0, count: Upgrade.allCases.count)
    var decorations = Set<Upgrade>()
    var visits = [Int](repeating: 0, count: Regular.allCases.count)
    var letters = Set<Regular>()
    var unread = Set<Regular>()
    var plates = [Plate](repeating: Plate(), count: Treat.allCases.count)
    var orders: [Order] = [
        Order(id: 0, guest: .fox, treats: [.croissant]),
        Order(id: 1, guest: .tabby, treats: [.karak]),
        Order(id: 2, guest: .rabbit, treats: [.milk])
    ]
    var waiting: [Int: [Order]]?
    var seed: UInt64
    var nextID = 3
    var paidThrough: TimeInterval
    var previousClock: TimeInterval?
    var crowned = false
    var picnic: PicnicRecord?
    var street: ShopStreet?
    var cookies: CookieBook?
    var stand: CookieStand?
    var harbor: Harbor?
    var receipts: [TillSlip]?
    var paperChoice: Wrapping?
    var boxes: [Int: PackingSlip]?
    var bonuses: Set<BonusKind>?
    var rush: RushLedger?
    var nextStop: District? { District(rawValue: branches) }
    var awaitingChoice: Bool { dayServed >= dayGoal }
    var closingReward: Int { 15 + 10 * branches }
    var capacity: Int { 5 + level(.trays) * 2 }
    var passiveRate: Int { teamIncome.total }
    var feastReady: Bool { !awaitingChoice && !crowned && district == .palace && localServed[district.id] >= 24 }
    var menu: [Treat] { district.menu }
    var available: [Treat] { Array(menu.prefix(unlocked)) }
    var dailyOptions: [Special] {
        [Special.allCases[(day - 1) % 3], Special.allCases[day % 3]]
    }

    init(now: TimeInterval, seed: UInt64 = .random(in: 1...UInt64.max)) {
        self.seed = seed
        paidThrough = now
        for treat in Treat.allCases.prefix(unlocked) { plates[treat.id].stock = 1 }
    }

    func level(_ upgrade: Upgrade) -> Int { levels[upgrade.id] }
    func cost(_ upgrade: Upgrade) -> Int? { upgrade.costs.dropFirst(level(upgrade)).first }
    func known(_ food: Treat) -> Bool { food.id < unlocked || (food.id >= 6 && food.id < 5 + branches) }
    func canLearn(_ food: Treat) -> Bool { food.id == unlocked && food.cost > 0 }
    func canOpen(_ spot: District) -> Bool {
        spot == nextStop && coins >= spot.price && unlocked == 6 && localServed[spot.id-1] >= spot.visits
    }
    func quantity(_ treat: Treat, at location: District? = nil) -> Int {
        2 + level(.trays) + (special == .generous ? 1 : 0) + ((location ?? district) == .pier && treat.drink ? 1 : 0)
    }
    func duration(_ treat: Treat) -> Double {
        max(1.45, treat.seconds * (1 - 0.12 * Double(level(.oven))) * (special == .quick ? 0.75 : 1))
    }
    func missing(_ order: Order) -> [Treat] { order.treats.filter { plates[$0.id].stock == 0 } }
    func total(_ order: Order) -> Int { quote(order).total }

    private mutating func roll(_ count: Int) -> Int {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Int((seed >> 32) % UInt64(count))
    }

    private mutating func makeOrder() -> Order {
        defer { nextID += 1 }
        let roster = min(9, unlocked + branches)
        let pool = Regular.allCases.prefix(roster).filter { candidate in !orders.contains(where: { $0.guest == candidate }) }
        let menu = available
        if day > 1, nextID % 5 == 0, !orders.contains(where: \.isRiddle) {
            let held = Set((waiting ?? [:]).values.flatMap { $0 }.filter(\.isRiddle).map(\.guest))
            let candidates = pool.filter {
                menu.contains($0.favorite) && visits[$0.id] > 0 && !letters.contains($0) && !held.contains($0)
            }
            let local = candidates.first(where: { $0.favorite == district.specialty })
            if let regular = local ?? candidates.max(by: { visits[$0.id] < visits[$1.id] }) {
                return Order(id: nextID, guest: regular, treats: [regular.favorite], isRiddle: true)
            }
        }
        let guest = pool[roll(pool.count)]
        let first: Treat
        if nextID == 3 { first = .croissant }
        else if menu.count == 6 && roll(100) < 32 { first = district.specialty }
        else if letters.contains(guest) && menu.contains(guest.favorite) && roll(3) == 0 { first = guest.favorite }
        else { first = menu[roll(menu.count)] }
        var treats = [first]
        if served >= 6 && roll(100) < [28, 50, 45, 62, 72][district.id] {
            let options = menu.filter { !treats.contains($0) }
            treats.append(options[roll(options.count)])
            if district == .palace && roll(2) == 0 {
                let third = menu.filter { !treats.contains($0) }
                treats.append(third[roll(third.count)])
            }
        }
        return Order(id: nextID, guest: guest, treats: treats)
    }

    mutating func earn(_ amount: Int) {
        coins += amount
        earned += amount
        dayIncome += amount
    }

    @discardableResult
    mutating func start(_ treat: Treat, now: TimeInterval) -> Bool {
        let plate = plates[treat.id]
        guard !awaitingChoice, available.contains(treat), plate.batch == nil, plate.stock < capacity else { return false }
        plates[treat.id].batch = Batch(start: now, duration: duration(treat), quantity: min(capacity - plate.stock, quantity(treat)))
        return true
    }

    private mutating func finish(_ treat: Treat) {
        guard let batch = plates[treat.id].batch else { return }
        plates[treat.id].stock = min(capacity, plates[treat.id].stock + batch.quantity)
        plates[treat.id].batch = nil
        batches += 1
    }

    @discardableResult
    mutating func collectPerfect(_ treat: Treat, now: TimeInterval, relaxed: Bool = false) -> Int {
        guard !awaitingChoice, menu.contains(treat), let batch = plates[treat.id].batch,
              now >= batch.start, now < batch.finish,
              relaxed || Batch.gold.contains(batch.fraction(now)) else { return 0 }
        let tip = (4 + district.id) * (district == .mountain ? 2 : 1)
        finish(treat)
        perfect += 1
        dayPerfect += 1
        earn(tip)
        return tip
    }

    @discardableResult
    mutating func settle(now: TimeInterval) -> Int {
        for treat in Treat.allCases {
            if let batch = plates[treat.id].batch, now >= batch.finish || batch.start > now + 1 {
                finish(treat)
            }
        }
        // Re-anchor after a substantial clock correction. Keep the old boundary
        // so switching back to that timestamp cannot immediately repeat a payout.
        guard now.isFinite, abs(now) < 100_000_000_000 else { return 0 }
        if now < paidThrough - 2 {
            previousClock = max(previousClock ?? paidThrough, paidThrough)
            paidThrough = now
            return 0
        }
        if let boundary = previousClock, now >= boundary {
            paidThrough = max(boundary, paidThrough)
            previousClock = nil
        }
        // Consume the full interval even if the award hits the four-hour cap.
        let minutes = Int(max(0, now - paidThrough) / 60)
        guard minutes > 0 else { return 0 }
        paidThrough += Double(minutes) * 60
        let away = min(minutes, Self.awayLimit) * passiveRate
        earn(away)
        return away
    }

    mutating func solve(_ order: Order, with choice: Treat) -> Bool {
        guard let i = orders.firstIndex(of: order), order.isRiddle, !order.answered, choice == order.guest.favorite else { return false }
        orders[i].answered = true
        return true
    }

    mutating func serve(_ order: Order, now: TimeInterval) -> Sale? {
        guard !awaitingChoice, let position = orders.firstIndex(of: order), missing(order).isEmpty,
              !order.isRiddle || order.answered else { return nil }
        let receipt = quote(order)
        let price = receipt.total
        // The printed receipt keeps the design even if this empties the tin.
        let cookie = recordCookie(on: order)
        for treat in order.treats {
            plates[treat.id].stock -= 1
            if level(.baker) > 0 && plates[treat.id].stock == 0 { start(treat, now: now) }
        }
        let newLetter = order.isRiddle && letters.insert(order.guest).inserted
        if newLetter { unread.insert(order.guest) }
        earn(price)
        printReceipt(receipt)
        localServed[district.id] += 1
        countSpecialty(order)
        visits[order.guest.id] += 1
        served += 1
        dayServed += 1
        let replacement = makeOrder()
        orders[position] = replacement
        return Sale(order: order, coins: price, letter: newLetter, completedDay: awaitingChoice,
                    cookiePrice: cookie, soldCookie: receipt.design)
    }

    mutating func newDay(_ offer: Special) -> Bool {
        guard awaitingChoice && dailyOptions.contains(offer) else { return false }
        earn(closingReward)
        special = offer
        day += 1
        dayGoal = min(20, 8 + day * 2)
        dayIncome = 0
        dayServed = 0
        dayPerfect = 0
        bonuses = nil
        beginCookieDay()
        return true
    }

    mutating func learn(_ treat: Treat) -> Bool {
        guard canLearn(treat), coins >= treat.cost else { return false }
        coins -= treat.cost
        unlocked += 1
        plates[treat.id].stock = 2
        return true
    }

    mutating func buy(_ upgrade: Upgrade, now: TimeInterval) -> Bool {
        guard let price = cost(upgrade), coins >= price else { return false }
        settle(now: now)
        coins -= price
        levels[upgrade.id] += 1
        if upgrade.decor { decorations.insert(upgrade) }
        if upgrade == .apron { paperChoice = nil }
        if upgrade == .baker {
            for treat in available where plates[treat.id].stock == 0 { start(treat, now: now) }
        }
        return true
    }

    mutating func travel(to destination: District, now: TimeInterval) -> Bool {
        guard destination != district && !awaitingChoice else { return false }
        if destination.id >= branches {
            guard canOpen(destination) else { return false }
            settle(now: now)
            coins -= destination.price
            branches += 1
            plates[destination.specialty.id].stock = 2
        }
        // Guests keep their places in the shop they visited, including
        // already-solved mystery orders. Only stock and the till are shared.
        if waiting == nil { waiting = [:] }
        waiting?[district.id] = orders
        district = destination
        if let queue = waiting?.removeValue(forKey: district.id) {
            orders = queue
        } else {
            let host: [Regular] = [.camel, .hedgehog, .duck, .pup, .fox]
            orders = [Order(id: nextID, guest: host[district.id], treats: [district.specialty])]
            nextID += 1
            while orders.count < 3 {
                let order = makeOrder()
                orders.append(order)
            }
        }
        if level(.baker) > 0 {
            for treat in available where plates[treat.id].stock == 0 { start(treat, now: now) }
        }
        return true
    }

    mutating func feast(now: TimeInterval = Date.now.timeIntervalSince1970) -> Bool {
        guard feastReady, menu.allSatisfy({ plates[$0.id].stock > 0 }) else { return false }
        for treat in menu {
            plates[treat.id].stock -= 1
            if level(.baker) > 0, plates[treat.id].stock == 0 { start(treat, now: now) }
        }
        picnic = PicnicRecord(bakery: self)
        crowned = true
        earn(2_000)
        return true
    }
}
