import Foundation
import XCTest
@testable import Honeydune

final class CookieStandTests: XCTestCase {
    private let openingTime: TimeInterval = 10_000
    private let original = Cookie(ribbons: [Ribbon(color: .vanilla, points: [.center])])
    private let redesign = Cookie(ribbons: [Ribbon(color: .mint, points: [.center])])

    func testPriceUnlocksRequireDayTwoFinishedSignatureAndFullMenuForLocal() throws {
        var shop = Bakery(now: openingTime, seed: 21)
        XCTAssertTrue(shop.keepDraft(original, for: nil))
        for price in CookiePrice.allCases {
            XCTAssertFalse(shop.canOffer(price))
            XCTAssertFalse(shop.stockCookies(at: price))
        }

        try reachNextDay(in: &shop, choosing: .tips)
        XCTAssertEqual(shop.day, 2)
        for price in CookiePrice.allCases {
            XCTAssertFalse(shop.canOffer(price), "An unfinished drawing cannot unlock \(price)")
            XCTAssertFalse(shop.stockCookies(at: price))
        }

        XCTAssertEqual(shop.deliver(original, for: nil), 0)
        XCTAssertTrue(shop.canOffer(.counter))
        XCTAssertTrue(shop.canOffer(.drink))
        XCTAssertFalse(shop.canOffer(.local))
        XCTAssertFalse(shop.stockCookies(at: .local))
        shop.coins = 300
        XCTAssertTrue(shop.learn(.tart))
        XCTAssertFalse(shop.canOffer(.local))
        XCTAssertTrue(shop.learn(.bun))
        XCTAssertTrue(shop.canOffer(.local))

        shop.coins = 23
        let shortOfCoins = shop
        XCTAssertFalse(shop.stockCookies(at: .local))
        XCTAssertFalse(shop.reprice(.drink))
        XCTAssertEqual(shop, shortOfCoins)
        shop.coins += 1
        XCTAssertTrue(shop.stockCookies(at: .local))
        XCTAssertEqual(shop.coins, 0)
        XCTAssertEqual(shop.stall.stock, 6)
        XCTAssertEqual(shop.stall.netProfit, -24)
        XCTAssertTrue(SavedGame(bakery: shop).valid)

        var openingDay = Bakery(now: openingTime, seed: 21)
        XCTAssertEqual(openingDay.deliver(original, for: nil), 0)
        for price in CookiePrice.allCases {
            XCTAssertFalse(openingDay.canOffer(price), "A finished sign alone cannot unlock \(price) on day one")
            XCTAssertFalse(openingDay.stockCookies(at: price))
        }
    }

    func testDrinkComboQuotesAndPaysExactlyOnceOnlyForReadyTickets() throws {
        var shop = try preparedShop()
        XCTAssertTrue(shop.stockCookies(at: .drink))
        let plain = ticket([.croissant], in: &shop, lane: 0)
        let combo = ticket([.roll, .karak], in: &shop, lane: 1)
        XCTAssertNil(shop.cookiePrice(for: plain))
        XCTAssertEqual(shop.cookiePrice(for: combo), .drink)
        XCTAssertEqual(shop.total(plain), 13)
        XCTAssertEqual(shop.total(combo), 44) // Roll 12, karak 14, today's tip 5, cookie 13.

        shop.plates[Treat.karak.id].stock = 0
        let waitingForKarak = shop
        XCTAssertNil(shop.serve(combo, now: clock(shop)))
        XCTAssertEqual(shop, waitingForKarak)
        let plainSale = try serveTicket(in: &shop, lane: 0)
        XCTAssertNil(plainSale.cookiePrice)
        XCTAssertNil(plainSale.soldCookie)
        XCTAssertEqual(shop.stall.stock, 6)

        let before = shop
        let sale = try serveTicket(in: &shop, lane: 1)
        XCTAssertEqual(sale, Sale(order: combo, coins: 44, letter: false, completedDay: false, cookiePrice: .drink, soldCookie: original))
        XCTAssertEqual(shop.coins - before.coins, 44)
        XCTAssertEqual(shop.earned - before.earned, 44)
        XCTAssertEqual(shop.dayIncome - before.dayIncome, 44)
        XCTAssertEqual(shop.served - before.served, 1)
        XCTAssertEqual(shop.stall.stock, 5)
        XCTAssertEqual(shop.stall.sold, 1)
        XCTAssertEqual(shop.stall.todaySold, 1)
        XCTAssertEqual(shop.stall.revenue, 13)
        XCTAssertEqual(shop.stall.todayRevenue, 13)

        let after = shop
        XCTAssertNil(shop.cookiePrice(for: combo))
        XCTAssertNil(shop.serve(combo, now: clock(shop)))
        XCTAssertEqual(shop, after)
        XCTAssertTrue(SavedGame(bakery: shop).valid)
    }

    func testMysteryGetsCookieOnlyAfterCorrectAnswerUpdatesCurrentTicket() throws {
        var shop = try preparedShop()
        let current = shop.orders[2]
        let guest = try XCTUnwrap([Regular.tabby, .rabbit].first { candidate in
            !shop.orders.prefix(2).contains { $0.guest == candidate }
        })
        let clue = Order(id: current.id, guest: guest, treats: [guest.favorite], isRiddle: true)
        shop.orders[2] = clue
        XCTAssertTrue(shop.stockCookies(at: .drink))
        let sealed = shop
        XCTAssertNil(shop.cookiePrice(for: clue))
        XCTAssertFalse(shop.solve(clue, with: .croissant))
        XCTAssertNil(shop.serve(clue, now: clock(shop)))
        XCTAssertEqual(shop, sealed)

        XCTAssertTrue(shop.solve(clue, with: guest.favorite))
        let solved = shop.orders[2]
        XCTAssertEqual(shop.cookiePrice(for: solved), .drink)
        XCTAssertNil(shop.cookiePrice(for: clue))
        XCTAssertNil(shop.serve(clue, now: clock(shop)))
        let sale = try serveTicket(in: &shop, lane: 2)
        XCTAssertEqual(sale.order, solved)
        XCTAssertTrue(sale.letter)
        XCTAssertEqual(sale.cookiePrice, .drink)
        XCTAssertEqual(sale.coins, guest.favorite.price + 38) // Mystery 20, today's tip 5, cookie 13.
        XCTAssertEqual(shop.stall.stock, 5)
        XCTAssertEqual(shop.stall.todaySales, [.drink: 1])
        XCTAssertTrue(SavedGame(bakery: shop).valid)
    }

    func testRepricePreservesSoldBucketsAndActiveDesignUntilReplenished() throws {
        var shop = try preparedShop()
        let untapped = shop
        XCTAssertTrue(shop.stockCookies(at: .counter))
        XCTAssertEqual(shop.coins, untapped.coins - 24)
        XCTAssertEqual(shop.earned, untapped.earned)
        XCTAssertEqual(shop.dayIncome, untapped.dayIncome)
        let stocked = shop
        XCTAssertFalse(shop.stockCookies(at: .drink))
        XCTAssertFalse(shop.reprice(.local))
        XCTAssertEqual(shop, stocked)

        let plain = ticket([.croissant], in: &shop, lane: 0)
        XCTAssertEqual(shop.cookiePrice(for: plain), .counter)
        let counterSale = try serveTicket(in: &shop, lane: 0)
        XCTAssertEqual(counterSale.coins, 21)
        XCTAssertEqual(counterSale.cookiePrice, .counter)
        XCTAssertEqual(shop.deliver(redesign, for: nil), 0)
        XCTAssertEqual(shop.album.signature, redesign)
        XCTAssertEqual(shop.stall.design, original)

        let oldBalance = shop.coins
        XCTAssertTrue(shop.reprice(.drink))
        XCTAssertEqual(shop.coins, oldBalance)
        XCTAssertEqual(shop.stall.stock, 5)
        XCTAssertEqual(shop.stall.design, original)
        _ = ticket([.karak], in: &shop, lane: 1)
        let drinkSale = try serveTicket(in: &shop, lane: 1)
        XCTAssertEqual(drinkSale.cookiePrice, .drink)
        XCTAssertEqual(drinkSale.coins, 32)

        XCTAssertTrue(shop.reprice(.counter))
        for index in 0..<4 {
            let sale = try serveTicket(in: &shop, lane: index % 3)
            XCTAssertEqual(sale.cookiePrice, .counter)
            XCTAssertEqual(sale.soldCookie, original, "The takeaway must match the purchased design, even for cookie six")
            XCTAssertEqual(shop.slips.last?.design, original)
        }
        XCTAssertEqual(shop.stall.stock, 0)
        XCTAssertNil(shop.stall.design)
        XCTAssertEqual(shop.stall.sales, [.counter: 5, .drink: 1])
        XCTAssertEqual(shop.stall.todaySales, [.counter: 5, .drink: 1])
        XCTAssertEqual(shop.stall.revenue, 53)
        XCTAssertEqual(shop.stall.todayRevenue, 53)
        XCTAssertEqual(shop.stall.netProfit, 29)
        XCTAssertFalse(shop.reprice(.drink))
        let afterSellout = try serveTicket(in: &shop, lane: 0)
        XCTAssertNil(afterSellout.cookiePrice)
        XCTAssertEqual(shop.stall.sold, 6)

        let beforeRestock = shop
        XCTAssertTrue(shop.stockCookies(at: .drink))
        XCTAssertEqual(shop.coins, beforeRestock.coins - 24)
        XCTAssertEqual(shop.stall.design, redesign)
        XCTAssertEqual(shop.stall.stock, 6)
        XCTAssertEqual(shop.stall.sales, beforeRestock.stall.sales)
        XCTAssertEqual(shop.stall.netProfit, 5)
        XCTAssertTrue(SavedGame(bakery: shop).valid)
    }

    func testClosingTicketPaysCookieAndNextDayResetsOnlyToday() throws {
        var shop = try preparedShop()
        while shop.dayServed < shop.dayGoal - 1 {
            _ = try serveTicket(in: &shop, lane: shop.dayServed % 3)
        }
        XCTAssertTrue(shop.stockCookies(at: .counter))
        _ = ticket([.croissant], in: &shop, lane: 0)
        let closing = try serveTicket(in: &shop, lane: 0)
        XCTAssertTrue(closing.completedDay)
        XCTAssertEqual(closing.coins, 21)
        XCTAssertEqual(closing.cookiePrice, .counter)
        XCTAssertEqual(shop.stall.todaySales, [.counter: 1])
        XCTAssertTrue(SavedGame(bakery: shop).valid)

        let snapshot = shop
        let openTicket = shop.orders[1]
        XCTAssertNil(shop.cookiePrice(for: openTicket))
        XCTAssertNil(shop.serve(openTicket, now: clock(shop)))
        XCTAssertFalse(shop.stockCookies(at: .counter))
        XCTAssertFalse(shop.reprice(.drink))
        XCTAssertEqual(shop, snapshot)

        XCTAssertTrue(shop.newDay(.quick))
        XCTAssertFalse(shop.newDay(.quick))
        XCTAssertEqual(shop.coins - snapshot.coins, 25)
        XCTAssertEqual(shop.earned - snapshot.earned, 25)
        XCTAssertEqual(shop.dayIncome, 0)
        XCTAssertEqual(shop.stall.todaySold, 0)
        XCTAssertEqual(shop.stall.todayRevenue, 0)
        XCTAssertEqual(shop.stall.sold, 1)
        XCTAssertEqual(shop.stall.revenue, 8)
        XCTAssertEqual(shop.stall.netProfit, -16)
        XCTAssertEqual(shop.stall.stock, 5)
        XCTAssertEqual(shop.stall.design, original)
        XCTAssertNil(shop.serve(closing.order, now: clock(shop)))
        XCTAssertTrue(SavedGame(bakery: shop).valid)
    }

    func testLocalOfferFollowsCurrentDistrictAndStockSurvivesTravelAndBackup() throws {
        var shop = try preparedShop()
        try reachNextDay(in: &shop, choosing: .quick)
        shop.coins = 600
        XCTAssertTrue(shop.learn(.tart))
        XCTAssertTrue(shop.learn(.bun))
        XCTAssertTrue(shop.stockCookies(at: .local))
        _ = ticket([.croissant], in: &shop, lane: 0)
        XCTAssertNil(shop.cookiePrice(for: shop.orders[0]))
        let loyalGuest = ticket([.bun], in: &shop, lane: 1).guest
        XCTAssertTrue(shop.letters.contains(loyalGuest))
        let palm = try serveTicket(in: &shop, lane: 1)
        XCTAssertEqual(palm.cookiePrice, .local)
        XCTAssertEqual(palm.coins, 49) // Date bun 23, Palm specialty 5, regular 3, cookie 18.
        let parked = ticket([.bun], in: &shop, lane: 2)
        XCTAssertEqual(shop.cookiePrice(for: parked), .local)

        let palmStock = shop.stall
        XCTAssertTrue(shop.travel(to: .rose, now: clock(shop)))
        XCTAssertEqual(shop.stall, palmStock)
        XCTAssertNil(shop.cookiePrice(for: parked))
        XCTAssertNil(shop.serve(parked, now: clock(shop)))
        XCTAssertEqual(shop.orders[0].treats, [.macaron])
        let rose = try serveTicket(in: &shop, lane: 0)
        XCTAssertEqual(rose.cookiePrice, .local)
        XCTAssertEqual(rose.coins, 56) // Macaron 31, Rose markup 7, cookie 18.
        XCTAssertEqual(shop.stall.stock, 4)
        XCTAssertEqual(shop.stall.todaySales, [.local: 2])

        let backup = try BakeryBackup.decode(BakeryBackup(shop).encode())
        XCTAssertEqual(backup.bakery, shop)
        var restored = backup.bakery
        XCTAssertTrue(restored.travel(to: .palm, now: clock(restored)))
        XCTAssertEqual(restored.stall, shop.stall)
        XCTAssertEqual(restored.orders[2], parked)
        let last = try serveTicket(in: &restored, lane: 2)
        XCTAssertEqual(last.cookiePrice, .local)
        XCTAssertEqual(restored.stall.stock, 3)
        XCTAssertEqual(restored.stall.sold, 3)
        XCTAssertEqual(restored.stall.revenue, 54)
        XCTAssertTrue(SavedGame(bakery: restored).valid)
    }

    func testMalformedStandRejectsExtremesAndImpossibleTodayOrLifetimeTotals() throws {
        var shop = try preparedShop()
        XCTAssertTrue(shop.stockCookies(at: .counter))
        for lane in 0..<2 {
            _ = try serveTicket(in: &shop, lane: lane)
        }
        XCTAssertTrue(shop.reprice(.drink))
        _ = ticket([.croissant], in: &shop, lane: 2)
        while shop.dayServed < shop.dayGoal {
            _ = try serveTicket(in: &shop, lane: 2)
            if !shop.awaitingChoice {
                _ = ticket([.croissant], in: &shop, lane: 2)
            }
        }
        XCTAssertTrue(shop.newDay(.quick))
        _ = ticket([.karak], in: &shop, lane: 0)
        _ = try serveTicket(in: &shop, lane: 0)
        _ = ticket([.croissant], in: &shop, lane: 1)
        _ = try serveTicket(in: &shop, lane: 1)
        XCTAssertEqual(shop.stall.stock, 3)
        XCTAssertEqual(shop.stall.sales, [.counter: 2, .drink: 1])
        XCTAssertEqual(shop.stall.todaySales, [.drink: 1])
        let valid = try BakeryBackup(shop).encode()
        XCTAssertEqual(try BakeryBackup.decode(valid).bakery, shop)

        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: valid) as? [String: Any])
        let game = try XCTUnwrap(record["bakery"] as? [String: Any])
        let stand = try XCTUnwrap(game["stand"] as? [String: Any])
        let cases: [(String, String, Any)] = [
            ("overflowing stock", "stock", Int.max),
            ("negative stock", "stock", -1),
            ("fraction of a purchased batch", "stock", 2),
            ("missing design with stock", "design", NSNull()),
            ("overflowing lifetime sales", "sales", try encodedCounts([.counter: Int.max])),
            ("overflowing daily sales", "todaySales", try encodedCounts([.drink: Int.max])),
            ("negative daily sales", "todaySales", try encodedCounts([.drink: -1])),
            ("more cookies than lifetime orders", "sales", try encodedCounts([.counter: 26, .drink: 1])),
            ("more cookies than today's orders", "todaySales", try encodedCounts([.counter: 2, .drink: 1])),
            ("more cookies at a price today than at that price lifetime", "todaySales", try encodedCounts([.drink: 2]))
        ]
        for (reason, field, value) in cases {
            var changedStand = stand
            changedStand[field] = value
            var changedGame = game
            changedGame["stand"] = changedStand
            try assertRejected(record, with: changedGame, reason: reason)
        }

        var lowDayIncome = game
        lowDayIncome["dayIncome"] = 12
        try assertRejected(record, with: lowDayIncome, reason: "cookie revenue exceeds today's income")
        var lowLifetimeIncome = game
        lowLifetimeIncome["earned"] = 28
        lowLifetimeIncome["dayIncome"] = 20
        try assertRejected(record, with: lowLifetimeIncome, reason: "cookie revenue exceeds lifetime income")

        var earlier = stand
        earlier["sales"] = try encodedCounts([.counter: 21, .drink: 1])
        earlier["stock"] = 2
        var tooManyEarlierSales = game
        tooManyEarlierSales["stand"] = earlier
        try assertRejected(record, with: tooManyEarlierSales, reason: "more earlier cookie sales than earlier orders")
    }

    func testOlderSavesAndBackupsWithoutStandStillLoad() throws {
        var oldBakery = try preparedShop()
        oldBakery.receipts = nil  // These predate the till and cookie stand.
        let encoder = JSONEncoder()
        let backup = try BakeryBackup(oldBakery).encode()
        var record = try XCTUnwrap(JSONSerialization.jsonObject(with: backup) as? [String: Any])
        for version in 1...2 {
            let save = SavedGame(bakery: oldBakery, version: version, revision: 4)
            let decoded = try JSONDecoder().decode(SavedGame.self, from: encoder.encode(save))
            XCTAssertTrue(decoded.readable)
            XCTAssertNil(decoded.bakery.stand)
            XCTAssertEqual(decoded.bakery, oldBakery)
            record["version"] = version
            let restored = try BakeryBackup.decode(JSONSerialization.data(withJSONObject: record))
            XCTAssertEqual(restored.bakery, oldBakery)
        }
    }

    private func preparedShop() throws -> Bakery {
        var shop = Bakery(now: openingTime, seed: 21)
        XCTAssertEqual(shop.deliver(original, for: nil), 0)
        try reachNextDay(in: &shop, choosing: .tips)
        XCTAssertTrue(SavedGame(bakery: shop).valid)
        return shop
    }

    private func clock(_ shop: Bakery) -> TimeInterval {
        openingTime + TimeInterval(shop.served) * 10
    }

    private func reachNextDay(in shop: inout Bakery, choosing special: Special) throws {
        for lane in 0..<(shop.dayGoal - shop.dayServed) {
            _ = try serveTicket(in: &shop, lane: lane % 3)
        }
        XCTAssertTrue(shop.newDay(special))
    }

    private func ticket(_ treats: [Treat], in shop: inout Bakery, lane: Int) -> Order {
        let current = shop.orders[lane]
        let ticket = Order(id: current.id, guest: current.guest, treats: treats)
        shop.orders[lane] = ticket
        return ticket
    }

    private func serveTicket(in shop: inout Bakery, lane: Int, file: StaticString = #filePath, line: UInt = #line) throws -> Sale {
        var order = shop.orders[lane]
        if order.isRiddle && !order.answered {
            XCTAssertTrue(shop.solve(order, with: order.guest.favorite), file: file, line: line)
            order = shop.orders[lane]
        }
        let now = clock(shop)
        for treat in shop.missing(order) {
            XCTAssertTrue(shop.start(treat, now: now), file: file, line: line)
        }
        shop.settle(now: now + 8)
        return try XCTUnwrap(shop.serve(order, now: now + 8), "Could not serve ticket \(order.id)", file: file, line: line)
    }

    private func encodedCounts(_ counts: [CookiePrice: Int]) throws -> Any {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(counts))
    }

    private func assertRejected(
        _ record: [String: Any],
        with bakery: [String: Any],
        reason: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        var changed = record
        changed["bakery"] = bakery
        let data = try JSONSerialization.data(withJSONObject: changed)
        let snapshot = try JSONDecoder().decode(BakeryBackup.self, from: data)
        XCTAssertFalse(SavedGame(bakery: snapshot.bakery).valid, reason, file: file, line: line)
        XCTAssertThrowsError(try BakeryBackup.decode(data), reason, file: file, line: line) { error in
            XCTAssertEqual(error as? BakeryBackup.Failure, .invalid, reason, file: file, line: line)
        }
    }
}
