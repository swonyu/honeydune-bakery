import Foundation

/// A receipt stores the conditions at sale time. Moving shops, changing the
/// wrapping or earning a new friendship must never reprice an old order.
struct TillSlip: Codable, Equatable, Identifiable {
    static let limit = 8
    let id: Int
    let day: Int
    let district: District
    let guest: Regular
    let treats: [Treat]
    let wrapping: Int
    let tipJar: Bool
    let loyal: Bool
    let welcoming: Bool
    let mystery: Bool
    let cookie: CookiePrice?
    let design: Cookie?
    let paper: Wrapping?

    var subtotal: Int { treats.reduce(0) { $0 + $1.price } }
    var locationPrice: Int { subtotal * district.id / 4 }
    var wrappingTip: Int { wrapping * 3 }
    var dailyTip: Int { tipJar ? 5 : 0 }
    var loyalTip: Int { loyal ? 3 : 0 }
    var friendTip: Int { welcoming ? 5 : 0 }
    var clueTip: Int { mystery ? 20 : 0 }
    var houseBonus: Int { district.bonus(for: treats) }
    var total: Int {
        let counter = subtotal + locationPrice + houseBonus + wrappingTip + dailyTip
        return counter + loyalTip + friendTip + clueTip + (cookie?.value ?? 0)
    }

    func valid(in game: Bakery) -> Bool {
        guard (1...game.day).contains(day), district.id < game.branches,
              (1...3).contains(treats.count), Set(treats).count == treats.count,
              treats.allSatisfy({ district.menu.prefix(game.unlocked).contains($0) }),
              (0...game.level(.apron)).contains(wrapping),
              game.visits[guest.id] > 0, game.localServed[district.id] > 0,
              !mystery || (game.letters.contains(guest) && !loyal && treats == [guest.favorite]),
              !loyal || game.letters.contains(guest)
        else { return false }
        if let paper, paper.id > wrapping { return false }
        if let design, cookie == nil || design.isBlank || !design.isValid { return false }
        if let cookie {
            let order = Order(id: id, guest: guest, treats: treats)
            guard day > 1, cookie.fits(order, at: district),
                  game.stall.sales[cookie, default: 0] > 0 else { return false }
        }
        return true
    }
}

enum Wrapping: Int, Codable, CaseIterable, Identifiable {
    case paper, peppermint, rose, tide, stars
    var id: Int { rawValue }
    var title: Words {
        switch self {
        case .paper: Words("Brown paper", "كيس ورقي")
        case .peppermint: Words("Mint stripes", "خطوط النعناع")
        case .rose: Words("Rose garden", "حديقة الورد")
        case .tide: Words("Sea glass", "زجاج البحر")
        case .stars: Words("Starry night", "ليلة مرصّعة بالنجوم")
        }
    }
}

extension District {
    func bonus(for items: [Treat]) -> Int {
        switch self {
        case .palm: items.contains(.bun) ? 5 : 0
        case .rose: items.count >= 2 ? 12 : 0
        case .palace: items.count == 3 ? 60 : 0
        case .pier, .mountain: 0
        }
    }

    var benefit: Words {
        switch self {
        case .palm: Words("Date buns earn 5 extra coins", "٥ عملات إضافية لخبزة التمر")
        case .rose: Words("Pairs earn 12 extra coins", "١٢ عملة إضافية لطلب من صنفين")
        case .pier: Words("One extra drink per batch", "مشروب إضافي في كل دفعة")
        case .mountain: Words("Perfect batches earn double tips", "مكافأة مضاعفة للدفعة المثالية")
        case .palace: Words("Trios earn 60 extra coins", "٦٠ عملة إضافية لطلب من ثلاثة أصناف")
        }
    }

    var bonusName: Words {
        switch self {
        case .palm: Words("Date bun bonus", "مكافأة خبزة التمر")
        case .rose: Words("Pair bonus", "مكافأة الصنفين")
        case .pier: Words("Extra drink", "مشروب إضافي")
        case .mountain: Words("Double tip", "مكافأة مضاعفة")
        case .palace: Words("Trio bonus", "مكافأة الأصناف الثلاثة")
        }
    }
}

/// One calculation feeds both the actual clock and the source list in the till.
struct TeamIncome: Equatable {
    let runner: Int
    let shops: Int
    let boxes: Int
    let stars: Int
    let boats: Int

    var total: Int { runner + shops + boxes + stars + boats }
}

extension Bakery {
    var teamIncome: TeamIncome {
        let olderShops = District.allCases.prefix(max(0, branches - 1))
        return TeamIncome(runner: level(.runner) * 4,
                          shops: olderShops.reduce(0) { $0 + $1.rate },
                          boxes: completedRoutes * 2,
                          stars: threeStarShops * 2,
                          boats: port.income)
    }

    var wrapping: Wrapping {
        paperChoice ?? Wrapping(rawValue: level(.apron)) ?? .paper
    }

    @discardableResult
    mutating func choosePaper(_ paper: Wrapping) -> Bool {
        guard !awaitingChoice, paper.id <= level(.apron), paper != wrapping else { return false }
        paperChoice = paper.id == level(.apron) ? nil : paper
        return true
    }

    var slips: [TillSlip] { receipts ?? [] }

    func quote(_ order: Order) -> TillSlip {
        let price = cookiePrice(for: order)
        return TillSlip(id: served + 1, day: day, district: district,
                 guest: order.guest, treats: order.treats,
                 wrapping: level(.apron), tipJar: special == .tips,
                 loyal: letters.contains(order.guest),
                 welcoming: shopfront(district).friend == order.guest,
                 mystery: order.isRiddle, cookie: price,
                 design: price == nil ? nil : stand?.design, paper: paperChoice)
    }

    mutating func printReceipt(_ quote: TillSlip) {
        if receipts == nil { receipts = [] }
        if slips.count == TillSlip.limit { receipts?.removeFirst() }
        receipts?.append(quote)
    }

    var validSlips: Bool {
        guard let receipts else { return true }
        guard (1...TillSlip.limit).contains(receipts.count), receipts.count <= served else { return false }
        var priorDay = 1
        var sum = 0
        var today = 0
        var todayCount = 0
        for (offset, slip) in receipts.enumerated() {
            // Check domains before adding any untrusted values.
            guard slip.id == served - receipts.count + offset + 1, slip.day >= priorDay,
                  slip.valid(in: self) else { return false }
            priorDay = slip.day
            sum += slip.total
            if slip.day == day {
                today += slip.total
                todayCount += 1
            }
        }
        return sum <= earned && today <= dayIncome && todayCount == min(dayServed, receipts.count)
    }
}
