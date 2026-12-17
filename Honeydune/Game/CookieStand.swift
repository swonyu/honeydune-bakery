import Foundation

enum CookiePrice: Int, Codable, CaseIterable, Identifiable {
    case counter = 8
    case drink = 13
    case local = 18

    var value: Int { rawValue }
    var id: Int { rawValue }

    func fits(_ order: Order, at district: District) -> Bool {
        guard !order.isRiddle || order.answered else { return false }
        switch self {
        case .counter: return true
        case .drink: return order.treats.contains(where: \.drink)
        case .local: return order.treats.contains(district.specialty)
        }
    }
}

struct CookieStand: Codable, Equatable {
    static let quantity = 6
    static let cost = 24

    // SavedGame uses the same upper bound for the lifetime order count.
    private static let maximumCount = 1_000_000_000_000_000

    fileprivate(set) var price: CookiePrice = .counter
    fileprivate(set) var design: Cookie?
    fileprivate(set) var stock = 0
    fileprivate(set) var sales: [CookiePrice: Int] = [:]
    fileprivate(set) var todaySales: [CookiePrice: Int] = [:]

    var sold: Int { tally(sales)?.sold ?? 0 }
    var revenue: Int { tally(sales)?.revenue ?? 0 }
    var todaySold: Int { tally(todaySales)?.sold ?? 0 }
    var todayRevenue: Int { tally(todaySales)?.revenue ?? 0 }
    var netProfit: Int {
        guard (0...Self.quantity).contains(stock), let totals = tally(sales) else { return 0 }
        let batches = (totals.sold + stock) / Self.quantity
        return totals.revenue - batches * Self.cost
    }

    private func tally(_ counts: [CookiePrice: Int]) -> (sold: Int, revenue: Int)? {
        var sold = 0
        var revenue = 0
        for (price, count) in counts {
            guard (0...Self.maximumCount).contains(count) else { return nil }
            sold += count
            revenue += count * price.value
        }
        return (sold, revenue)
    }

    func valid(in b: Bakery) -> Bool {
        guard (0...Self.quantity).contains(stock),
              let lifetime = tally(sales), let today = tally(todaySales),
              b.dayServed >= 0, b.dayServed <= b.served,
              lifetime.sold <= b.served, today.sold <= b.dayServed,
              lifetime.revenue <= b.earned, today.revenue <= b.dayIncome,
              todaySales.allSatisfy({ price, count in count <= sales[price, default: 0] }),
              lifetime.sold - today.sold <= b.served - b.dayServed,
              (lifetime.sold + stock).isMultiple(of: Self.quantity),
              (design != nil) == (stock > 0) else { return false }

        if let design, design.isBlank || !design.isValid { return false }
        if stock == 0 && lifetime.sold == 0 { return self == Self() }
        guard b.canOffer(price), b.day > 2 || today.sold == lifetime.sold else { return false }
        return sales[.local, default: 0] == 0 || b.canOffer(.local)
    }
}

extension Bakery {
    var stall: CookieStand { stand ?? CookieStand() }

    func canOffer(_ price: CookiePrice) -> Bool {
        day >= 2 && album.signature != nil && (price != .local || unlocked == 6)
    }

    @discardableResult
    mutating func stockCookies(at price: CookiePrice) -> Bool {
        var batch = stall
        guard !awaitingChoice, canOffer(price), batch.stock == 0, coins >= CookieStand.cost,
              let signature = album.signature, !signature.isBlank, signature.isValid else { return false }
        coins -= CookieStand.cost
        batch.price = price
        batch.design = signature
        batch.stock = CookieStand.quantity
        stand = batch
        return true
    }

    @discardableResult
    mutating func reprice(_ price: CookiePrice) -> Bool {
        guard !awaitingChoice, canOffer(price), let stock = stand?.stock, stock > 0 else { return false }
        stand?.price = price
        return true
    }

    func cookiePrice(for order: Order) -> CookiePrice? {
        guard let batch = stand, batch.stock > 0, batch.design != nil, canOffer(batch.price),
              !awaitingChoice, orders.contains(order), batch.price.fits(order, at: district) else { return nil }
        return batch.price
    }

    @discardableResult
    mutating func recordCookie(on order: Order) -> CookiePrice? {
        guard let price = cookiePrice(for: order), var batch = stand else { return nil }
        batch.stock -= 1
        batch.sales[price, default: 0] += 1
        batch.todaySales[price, default: 0] += 1
        if batch.stock == 0 { batch.design = nil }
        stand = batch
        return price
    }

    mutating func beginCookieDay() {
        stand?.todaySales.removeAll()
    }
}
