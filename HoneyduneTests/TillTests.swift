import XCTest
@testable import Honeydune

final class TillTests: XCTestCase {
    let now: TimeInterval = 5_000_000

    func testHistoryUsesWhatTheGuestPaidAcrossUpgradesAndDays() throws {
        var b = Bakery(now: now, seed: 317)
        var all: [TillSlip] = []
        var t = now
        for index in 0..<39 {
            if b.awaitingChoice { XCTAssertTrue(b.newDay(b.dailyOptions[0])) }
            if b.level(.apron) == 0 && b.coins >= 75 { XCTAssertTrue(b.buy(.apron, now: t)) }
            let lane = index % 3
            let original = b.orders[lane]
            if original.isRiddle {
                XCTAssertTrue(b.solve(original, with: original.guest.favorite))
            }
            let order = b.orders[lane]
            for food in b.missing(order) { XCTAssertTrue(b.start(food, now: t)) }
            t += 10
            b.settle(now: t)
            let earlier = b.coins
            let quote = b.quote(order)
            let sale = try XCTUnwrap(b.serve(order, now: t))
            XCTAssertEqual(b.coins, earlier + sale.coins)
            XCTAssertEqual(b.slips.last, quote)
            XCTAssertEqual(quote.total, sale.coins)
            XCTAssertEqual(quote.id, index + 1)
            XCTAssertEqual(quote.day, b.day)
            XCTAssertNil(b.serve(order, now: t))
            all.append(quote)
            XCTAssertEqual(b.slips, Array(all.suffix(8)))
            XCTAssertTrue(SavedGame(bakery: b).readable)
            let backup = try BakeryBackup(b).encode()
            let loaded = try BakeryBackup.decode(backup).bakery
            XCTAssertEqual(loaded, b)
            b = loaded
        }
        XCTAssertEqual(all[0].total, 8)
        XCTAssertEqual(all[1].total, 14)
        XCTAssertEqual(all[2].total, 10)
        XCTAssertEqual(b.slips.map(\.id), Array(32...39))
        XCTAssertEqual(b.level(.apron), 1)
        XCTAssertTrue(b.slips.allSatisfy { $0.wrappingTip == 3 })
        XCTAssertTrue(all.contains { $0.mystery })
        XCTAssertFalse(all.contains { $0.mystery && $0.loyal })
    }

    func testTheActualRegisterPricesAreIndependentOfHowTheReceiptIsDrawn() {
        let prices = [8,10,12,14,18,23,31,42,56,72]
        var b = Bakery(now: now)
        b.branches = 5
        b.unlocked = 6
        b.levels[Upgrade.apron.id] = 2
        b.special = .tips
        b.letters.insert(.fox)
        for site in District.allCases {
            b.district = site
            var tested = 0
            for mask in 1..<64 where mask.nonzeroBitCount <= 3 {
                let foods = site.menu.enumerated().compactMap { (index, food) in mask & (1 << index) == 0 ? nil : food }
                let order = Order(id: 65, guest: .fox, treats: foods)
                let foodPrice = foods.reduce(0) { $0 + prices[$1.id] }
                let perShop = Int(Double(foodPrice) * [1.0,1.25,1.5,1.75,2][site.id])
                var bonus = 0
                if site == .palm && foods.contains(.bun) { bonus += 5 }
                if site == .rose && foods.count > 1 { bonus += 12 }
                if site == .palace && foods.count == 3 { bonus += 60 }
                let slip = b.quote(order)
                XCTAssertEqual(slip.subtotal, foodPrice)
                XCTAssertEqual(slip.locationPrice, perShop - foodPrice)
                XCTAssertEqual(slip.houseBonus, bonus)
                XCTAssertEqual(slip.total, perShop + bonus + 6 + 5 + 3)
                XCTAssertEqual(b.total(order), slip.total)
                tested += 1
            }
            XCTAssertEqual(tested, 41)
        }
    }

    func testSelectedPapersNeverLoseAnEarnedBonusOrDoubleCharge() throws {
        var b = Bakery(now: now)
        b.coins = 8_000
        let order = b.orders[0]
        XCTAssertEqual(b.wrapping, .paper)
        XCTAssertFalse(b.choosePaper(.peppermint))
        for index in 1...4 {
            let price = try XCTUnwrap(b.cost(.apron))
            let before = b.coins
            XCTAssertTrue(b.buy(.apron, now: now))
            XCTAssertEqual(b.wrapping.id, index)
            XCTAssertEqual(before - b.coins, price)
            XCTAssertEqual(b.quote(order).wrappingTip, index * 3)
            let earned = b.total(order)
            for paper in Wrapping.allCases {
                if paper.id > index { XCTAssertFalse(b.choosePaper(paper)) }
                else {
                    b.choosePaper(paper)
                    XCTAssertEqual(b.wrapping, paper)
                }
                XCTAssertEqual(b.total(order), earned)
            }
            XCTAssertTrue(b.choosePaper(.paper))
            XCTAssertEqual(before - b.coins, price)
            XCTAssertEqual(try BakeryBackup.decode(BakeryBackup(b).encode()).bakery.wrapping, .paper)
        }
        XCTAssertEqual(try XCTUnwrap(b.serve(order, now: now)).coins, 20)
        XCTAssertEqual(b.slips.last?.wrappingTip, 12)
        XCTAssertFalse(b.buy(.apron, now: now))
    }

    func testOldCounterDoesntInventReceiptsAndRestartsAtTheRightNumber() throws {
        var b = Bakery(now: now)
        for i in 0...2 { XCTAssertNotNil(b.serve(b.orders[i], now: now)) }
        b.receipts = nil
        let data = try JSONEncoder().encode(SavedGame(bakery: b, version: 4, revision: 42))
        let old = try JSONDecoder().decode(SavedGame.self, from: data)
        XCTAssertTrue(old.readable)
        b = old.bakery
        XCTAssertTrue(b.slips.isEmpty)
        XCTAssertTrue(b.start(.croissant, now: now))
        b.settle(now: now + 6)
        XCTAssertNotNil(b.serve(b.orders[0], now: now + 7))
        XCTAssertEqual(b.slips.map(\.id), [4])
        XCTAssertTrue(SavedGame(bakery: b).valid)
        XCTAssertFalse(SavedGame(bakery: b, version: 4).valid)
    }

    func testReceiptInputIsBoundedBeforeAnyTotalsAreComputed() throws {
        var b = Bakery(now: now)
        _ = try XCTUnwrap(b.serve(b.orders[0], now: now))
        let slip = try XCTUnwrap(b.slips.first)
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(slip)) as? [String:Any])
        let mutations: [(String, Any)] = [
            ("wrapping", Int.max), ("day", Int.min), ("id", Int.max), ("wrapping", -1),
            ("treats", [] as [Int]), ("treats", [0,0]), ("cookie", 13), ("loyal", true),
            ("district", 3), ("treats", [4]), ("mystery", true)
        ]
        for (key, value) in mutations {
            var row = base
            row[key] = value
            let modified = try JSONDecoder().decode(TillSlip.self, from: JSONSerialization.data(withJSONObject: row))
            b.receipts = [modified]
            XCTAssertFalse(SavedGame(bakery: b).valid, key)
        }
        b.receipts = Array(repeating: slip, count: 9)
        XCTAssertFalse(SavedGame(bakery: b).valid)
        b.receipts = [slip]
        b.paperChoice = .stars
        XCTAssertFalse(SavedGame(bakery: b).valid)
    }
}
