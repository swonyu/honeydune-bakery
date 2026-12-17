import Foundation
import XCTest
@testable import Honeydune

final class StorefrontTests: XCTestCase {
    private let now: TimeInterval = 10_000

    func testPaidDecorationChargesOnceAndCanBeReusedAcrossShops() throws {
        var bakery = Bakery(now: now, seed: 21)
        bakery.coins = 119
        let opening = bakery

        XCTAssertFalse(bakery.decorate(.palm, side: .left, with: .chair, buying: true))
        XCTAssertFalse(bakery.decorate(.rose, side: .left, with: .basket))
        XCTAssertFalse(bakery.decorate(.palm, side: .left, with: .palm, buying: true))
        XCTAssertEqual(bakery, opening)

        bakery.coins = 120
        XCTAssertFalse(bakery.decorate(.palm, side: .left, with: .chair))
        XCTAssertTrue(bakery.decorate(.palm, side: .left, with: .chair, buying: true))
        XCTAssertEqual(bakery.coins, 0)
        XCTAssertEqual(bakery.earned, 0)
        XCTAssertEqual(bakery.dayIncome, 0)
        XCTAssertTrue(bakery.owns(.chair))

        bakery.coins = 600
        bakery.unlocked = 6
        bakery.served = 18
        bakery.visits[Regular.fox.id] = 18
        bakery.localServed[District.palm.id] = 18
        XCTAssertTrue(bakery.travel(to: .rose, now: now))
        let balance = bakery.coins
        XCTAssertTrue(bakery.decorate(.rose, side: .right, with: .chair, buying: true))
        XCTAssertTrue(bakery.decorate(.rose, side: .right, with: nil))
        XCTAssertNil(bakery.shopfront(.rose).right)
        XCTAssertTrue(bakery.decorate(.rose, side: .right, with: .chair))
        XCTAssertEqual(bakery.shopfront(.rose).right, .chair)
        XCTAssertEqual(bakery.shopfront(.palm).left, .chair)
        XCTAssertEqual(bakery.shopfront(.palm).right, .board)
        XCTAssertEqual(bakery.coins, balance)

        let saved = SavedGame(bakery: bakery)
        XCTAssertTrue(saved.valid)
        let restored = try JSONDecoder().decode(SavedGame.self, from: JSONEncoder().encode(saved))
        XCTAssertEqual(restored, saved)
    }

    func testCollectorPrizeRequiresRealShipmentsAndSpecialtyService() throws {
        var bakery = Bakery(now: now, seed: 21)
        // Begin at the third delivery's sales gate with one specialty still needed.
        bakery.day = 3
        bakery.dayGoal = 14
        bakery.dayServed = 5
        bakery.unlocked = 6
        bakery.served = 25
        bakery.visits[Regular.fox.id] = 25
        bakery.localServed[District.palm.id] = 25
        bakery.street = ShopStreet(specials: [District.palm.id: 7])
        bakery.orders[0] = Order(id: 0, guest: .fox, treats: [.bun])
        for food in bakery.menu { bakery.plates[food.id].stock = 5 }

        XCTAssertTrue(SavedGame(bakery: bakery).valid)
        XCTAssertEqual(bakery.stars(at: .palm).count, 1)
        XCTAssertFalse(bakery.owns(.palm))
        try shipBox(in: &bakery, reward: 95)
        try shipBox(in: &bakery, reward: 114)
        XCTAssertNil(bakery.box)
        XCTAssertEqual(bakery.stars(at: .palm).count, 1)

        let specialty = bakery.orders[0]
        let sale = try XCTUnwrap(bakery.serve(specialty, now: now))
        XCTAssertEqual(sale.coins, 28)
        XCTAssertNil(bakery.serve(specialty, now: now))
        XCTAssertEqual(bakery.stars(at: .palm).specials, 8)
        XCTAssertEqual(bakery.stars(at: .palm).count, 2)
        XCTAssertFalse(bakery.owns(.palm))

        try shipBox(in: &bakery, reward: 133)
        XCTAssertTrue(bakery.stars(at: .palm).complete)
        XCTAssertEqual(bakery.threeStarShops, 1)
        XCTAssertEqual(bakery.starTotal, 3)
        XCTAssertTrue(bakery.owns(.palm))
        XCTAssertFalse(bakery.owns(.roses))
        let earnedBalance = bakery.coins
        XCTAssertTrue(bakery.decorate(.palm, side: .left, with: .palm))
        XCTAssertEqual(bakery.shopfront(.palm).left, .palm)
        XCTAssertEqual(bakery.coins, earnedBalance)
        XCTAssertEqual(bakery.earned, 370)
        XCTAssertEqual(bakery.settle(now: now + 60), 4)
        XCTAssertEqual(bakery.settle(now: now + 60), 0)
        XCTAssertEqual(bakery.coins, earnedBalance + 4)
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    func testInvitedRegularAddsOneSaleBonusAfterReceivingTheirFinishedCookie() throws {
        var bakery = Bakery(now: now, seed: 21)
        let riddle = Order(id: 0, guest: .fox, treats: [.croissant], isRiddle: true)
        bakery.orders[0] = riddle
        XCTAssertFalse(bakery.invite(.fox, to: .palm))
        XCTAssertTrue(bakery.solve(riddle, with: .croissant))
        let riddleSale = try XCTUnwrap(bakery.serve(bakery.orders[0], now: now))
        XCTAssertTrue(riddleSale.letter)

        var cookie = Cookie()
        XCTAssertTrue(cookie.stamp(Regular.fox.pattern, in: .vanilla))
        XCTAssertTrue(bakery.keepDraft(cookie, for: .fox))
        XCTAssertFalse(bakery.invite(.fox, to: .palm))
        let beforeGift = bakery.coins
        XCTAssertEqual(bakery.deliver(cookie, for: .fox), Regular.fox.commission)
        XCTAssertEqual(bakery.deliver(cookie, for: .fox), 0)
        XCTAssertEqual(bakery.coins, beforeGift + Regular.fox.commission)
        XCTAssertFalse(bakery.invite(.fox, to: .rose))

        let freshTicket = Order(id: bakery.orders[0].id, guest: .fox, treats: [.croissant])
        bakery.orders[0] = freshTicket
        bakery.plates[Treat.croissant.id].stock = 1
        XCTAssertEqual(bakery.total(freshTicket), 11)
        let beforeInvitation = bakery.coins
        XCTAssertTrue(bakery.invite(.fox, to: .palm))
        XCTAssertEqual(bakery.shopfront(.palm).friend, .fox)
        XCTAssertEqual(bakery.coins, beforeInvitation)
        XCTAssertEqual(bakery.total(bakery.orders[1]), 14)
        let sale = try XCTUnwrap(bakery.serve(freshTicket, now: now))
        XCTAssertEqual(sale.coins, 16)
        XCTAssertNil(bakery.serve(freshTicket, now: now))
        XCTAssertEqual(bakery.coins, beforeInvitation + 16)
        XCTAssertTrue(bakery.invite(nil, to: .palm))
        XCTAssertNil(bakery.shopfront(.palm).friend)
        XCTAssertTrue(SavedGame(bakery: bakery).valid)
    }

    func testArabicNameSurvivesReloadAndPicnicCapturesTheDisplayedName() throws {
        var bakery = Bakery(now: now, seed: 21)
        XCTAssertEqual(bakery.bakeryName(.en), "Honeydune Bakery")
        XCTAssertTrue(bakery.rename(" \nمَخبز\tالنور  ✨"))
        XCTAssertEqual(bakery.bakeryName(.en), "مَخبز النور")
        XCTAssertFalse(bakery.rename(" ✨ & ... "))
        XCTAssertEqual(ShopStreet.signText("12345678901234567   زائد"), "12345678901234567")
        let oversizedGlyph = "ب" + String(repeating: "\u{064E}", count: 60)
        XCTAssertEqual(ShopStreet.signText("نور" + oversizedGlyph), "نور")

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = SaveGame(folder: folder)
        let save = SavedGame(bakery: bakery, revision: 1)
        try disk.save(save)
        let (restored, status) = disk.load(now: now)
        XCTAssertEqual(status, .clean)
        XCTAssertEqual(restored.bakery.bakeryName(.en), "مَخبز النور")
        XCTAssertEqual(restored.bakery.bakeryName(.ar), "مَخبز النور")

        var renamed = restored.bakery
        let postcard = PicnicRecord(bakery: renamed)
        XCTAssertTrue(renamed.rename(" \n "))
        XCTAssertEqual(renamed.bakeryName(.en), "Honeydune Bakery")
        XCTAssertEqual(postcard.name, "مَخبز النور")
    }

    func testDamagedStreetSnapshotsCannotReplaceAValidSave() throws {
        var bakery = Bakery(now: now, seed: 21)
        XCTAssertTrue(bakery.rename("مخبز النور"))
        let backup = SavedGame(bakery: bakery, revision: 1)
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = SaveGame(folder: folder)
        try disk.save(backup)

        let impossibleStreets: [ShopStreet] = [
            ShopStreet(name: String(repeating: "أ", count: 19)),
            ShopStreet(name: "ب" + String(repeating: "\u{064E}", count: 60)),
            ShopStreet(owned: [.palm]),
            ShopStreet(layouts: [District.palm.id: Storefront(left: .chair)]),
            ShopStreet(layouts: [District.rose.id: Storefront()]),
            ShopStreet(layouts: [District.palm.id: Storefront(friend: .fox)]),
            ShopStreet(specials: [Int.max: 0]),
            ShopStreet(specials: [District.palm.id: Int.max])
        ]
        for street in impossibleStreets {
            var damaged = SavedGame(bakery: bakery, revision: 2)
            damaged.bakery.street = street
            XCTAssertFalse(damaged.valid, "\(street)")
            XCTAssertThrowsError(try disk.save(damaged))
            try JSONEncoder().encode(damaged).write(to: disk.url(0))
            let (restored, status) = disk.load(now: now)
            XCTAssertEqual(status, .recovered)
            XCTAssertEqual(restored, backup)
        }
    }

    func testDayCloseDefersStorefrontChangesAndPaysOnlyOnce() throws {
        var bakery = Bakery(now: now, seed: 21)
        bakery.served = 7
        bakery.visits[Regular.fox.id] = 7
        bakery.localServed[District.palm.id] = 7
        bakery.dayServed = 7
        _ = try XCTUnwrap(bakery.serve(bakery.orders[0], now: now))
        XCTAssertTrue(bakery.awaitingChoice)
        let closing = bakery
        XCTAssertFalse(bakery.rename("Evening Oven"))
        XCTAssertFalse(bakery.decorate(.palm, side: .left, with: .basket))
        XCTAssertFalse(bakery.invite(nil, to: .palm))
        XCTAssertEqual(bakery, closing)

        XCTAssertTrue(bakery.newDay(.generous))
        XCTAssertFalse(bakery.newDay(.generous))
        XCTAssertEqual(bakery.coins, closing.coins + 25)
        XCTAssertEqual(bakery.earned, closing.earned + 25)
        XCTAssertTrue(bakery.rename("Evening Oven"))
        XCTAssertTrue(bakery.decorate(.palm, side: .left, with: .basket))
        XCTAssertTrue(bakery.invite(nil, to: .palm))
    }

    private func shipBox(in bakery: inout Bakery, reward: Int) throws {
        let box = try XCTUnwrap(bakery.box)
        for slot in box.target.indices where bakery.arrangement(box)[slot] != box.target[slot] {
            let match = try XCTUnwrap(bakery.arrangement(box).firstIndex(of: box.target[slot]))
            XCTAssertTrue(bakery.swap(slot, match, in: box))
        }
        let balance = bakery.coins
        XCTAssertTrue(bakery.ship(box, now: now))
        XCTAssertFalse(bakery.ship(box, now: now))
        XCTAssertEqual(bakery.coins, balance + reward)
    }
}
