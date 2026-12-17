import XCTest
import UIKit
@testable import Honeydune

final class KeepsakeTests: XCTestCase {
    private func atLanternCourt() throws -> Bakery {
        var b = Bakery(now: 140_000, seed: 85)
        b.branches = 5
        b.unlocked = 6
        b.district = .palace
        b.day = 14
        b.localServed = [24, 42, 48, 54, 24]
        b.served = b.localServed.reduce(0, +)
        b.visits[0] = b.served
        for food in b.menu { b.plates[food.id].stock = 3 }
        var sign = Cookie()
        XCTAssertTrue(sign.stamp(.star, in: .berry))
        sign.ribbons.append(.init(color: .cocoa, points: [Crumb(0.44, 0.48)]))
        sign.ribbons.append(.init(color: .cocoa, points: [Crumb(0.56, 0.48)]))
        XCTAssertEqual(b.deliver(sign, for: nil), 0)
        return b
    }

    func testPhotoPreservesSignAndMilestoneWhenTheBusinessChanges() throws {
        var game = try atLanternCourt()
        let sign = try XCTUnwrap(game.album.signature)
        let before = game.coins
        XCTAssertTrue(game.feast(now: 140_001))
        XCTAssertEqual(game.coins, before + 2_000)
        let photo = try XCTUnwrap(game.picnic)
        XCTAssertEqual(photo.sign, sign)
        XCTAssertFalse(game.feast(now: 140_002))
        XCTAssertEqual(game.coins, before + 2_000)
        var newSign = Cookie()
        XCTAssertTrue(newSign.stamp(.palm, in: .mint))
        XCTAssertEqual(game.deliver(newSign, for: nil), 0)
        XCTAssertNotNil(game.serve(game.orders[0], now: 140_004))
        XCTAssertEqual(game.served, photo.orders + 1)
        XCTAssertTrue(SavedGame(bakery: game).valid)
        let json = try JSONEncoder().encode(game)
        let replay = try JSONDecoder().decode(Bakery.self, from: json)
        XCTAssertEqual(replay.picnic, photo)
        XCTAssertEqual(replay.album.signature, newSign)
        XCTAssertNotEqual(replay.picnic?.sign, newSign)
        var invalid = replay
        invalid.crowned = false
        XCTAssertFalse(SavedGame(bakery: invalid).valid)
        invalid.crowned = true
        invalid.day -= 1
        XCTAssertFalse(SavedGame(bakery: invalid).valid)
        // Games created before souvenir photos were added still load.
        invalid.picnic = nil
        // The just-issued receipt is also dated tomorrow. A pre-photo
        // record has neither keepsakes nor printed receipts.
        XCTAssertFalse(SavedGame(bakery: invalid).valid)
        invalid.receipts = nil
        XCTAssertTrue(SavedGame(bakery: invalid).valid)
    }

    @MainActor func testPostcardsRenderInBothLanguagesWithoutSharing() throws {
        var b = try atLanternCourt()
        XCTAssertTrue(b.feast(now: 140_001))
        var cookie = Cookie()
        let guest = Regular.fox
        XCTAssertTrue(cookie.stamp(guest.pattern, in: .mint))
        var scenes: [(String, PostcardScene)] = [
            ("Picnic", .picnic(try XCTUnwrap(b.picnic))),
            ("Gift", .cookie(cookie, guest)),
            ("Sign", .cookie(try XCTUnwrap(b.album.signature), nil))
        ]
        let identity = b
        for language in Language.allCases {
            b = identity
            scenes = Array(scenes.prefix(3))
            for site in District.allCases {
                let friend = Regular.allCases[(site.id + 5) % 9]
                let name = language("The Sunrise Bakery", "مخبز شروق الشمس")
                XCTAssertTrue(b.rename(name))
                var shop = FrontPhoto(game: b, site: site, l: language)
                shop.layout = Storefront(left: site.prize, right: OutdoorItem.allCases[site.id + 1], friend: friend)
                XCTAssertEqual(shop.name, name)
                XCTAssertTrue(shop.alt.contains(language(friend.name)))
                scenes.append(("Shop \(site.id)", .shop(shop)))
            }
            for (name, scene) in scenes {
                let postcard = try XCTUnwrap(Postcard(scene: scene, l: language).render())
                XCTAssertEqual(postcard.cgImage?.width, 1170)
                try checkPaperEdges(postcard)
                XCTAssertGreaterThan(postcard.size.height, 280)
                XCTAssertLessThan(postcard.size.height, 650)
                let png = try XCTUnwrap(postcard.pngData())
                XCTAssertGreaterThan(png.count, 100_000)
                let attachment = XCTAttachment(uniformTypeIdentifier: "public.png", name: "\(name) \(language.rawValue)", payload: png, userInfo: nil)
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
    }
}
