import Foundation

enum OutdoorItem: Int, CaseIterable, Codable, Identifiable {
    case cactus, board, basket, chair, postbox, gramophone, sweets
    case palm, roses, lemonade, coffee, fountain

    var id: Int { rawValue }
    var art: String { "outdoor\(id)" }

    var title: Words {
        switch self {
        case .cactus: Words("Prickly pear", "صبّار مزهر")
        case .board: Words("Croissant board", "لوحة كرواسون")
        case .basket: Words("Bread basket", "سلّة خبز")
        case .chair: Words("Café chair", "كرسي مقهى")
        case .postbox: Words("Postbox", "صندوق بريد")
        case .gramophone: Words("Gramophone", "جراموفون")
        case .sweets: Words("Gumball machine", "ماكينة علك")
        case .palm: Words("Date palm", "نخلة تمر")
        case .roses: Words("Rose cart", "عربة الورد")
        case .lemonade: Words("Lemon stand", "كشك الليمون")
        case .coffee: Words("Coffee table", "طاولة قهوة")
        case .fountain: Words("Star fountain", "نافورة النجمة")
        }
    }

    var price: Int? {
        switch self {
        case .cactus, .board, .basket: 0
        case .chair: 120
        case .postbox: 260
        case .gramophone: 540
        case .sweets: 900
        case .palm, .roses, .lemonade, .coffee, .fountain: nil
        }
    }

    // Collector pieces are earned by the neighborhood, never bought.
    var origin: District? { District(rawValue: id - Self.palm.id) }
}

enum FrontSide: Int, CaseIterable, Identifiable {
    case left, right
    var id: Int { rawValue }
}

struct Storefront: Equatable, Codable {
    var left: OutdoorItem? = .cactus
    var right: OutdoorItem? = .board
    var friend: Regular?

    subscript(_ side: FrontSide) -> OutdoorItem? {
        get { side == .left ? left : right }
        set {
            if side == .left { left = newValue } else { right = newValue }
        }
    }
}

struct ShopStreet: Equatable, Codable {
    static let nameLimit = 18
    var name: String?
    var owned = Set<OutdoorItem>()
    var layouts = [Int: Storefront]()
    var specials = [Int: Int]()

    // Keep the same one-line name on the signs, receipts and postcards.
    static func signText(_ raw: String) -> String {
        var allowed = CharacterSet.letters.union(.decimalDigits).union(.nonBaseCharacters)
        allowed.formUnion(CharacterSet(charactersIn: " &’'·.-"))
        let words = raw.precomposedStringWithCanonicalMapping.split(whereSeparator: \.isWhitespace)
        let simple = words.joined(separator: " ").unicodeScalars.filter { allowed.contains($0) }
        var result = String()
        for glyph in String(simple).prefix(Self.nameLimit) {
            guard result.utf8.count + String(glyph).utf8.count <= 96 else { break }
            result.append(glyph)
        }
        result = result.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return result.rangeOfCharacter(from: .letters.union(.decimalDigits)) == nil ? "" : result
    }

    func isValid(in game: Bakery) -> Bool {
        if let name, name.isEmpty || name != Self.signText(name) { return false }
        for (index, count) in specials {
            guard (0..<game.branches).contains(index), (0...game.localServed[index]).contains(count) else { return false }
        }
        guard owned.allSatisfy({ ($0.price ?? 0) > 0 }) else { return false }
        for (index, layout) in layouts {
            guard (0..<game.branches).contains(index) else { return false }
            if let friend = layout.friend, game.album.cookie(for: friend) == nil { return false }
            for item in [layout.left, layout.right].compactMap({ $0 }) where !game.owns(item) { return false }
        }
        return true
    }
}

struct ShopStars: Equatable {
    let guests: Int
    let guestGoal: Int
    let boxes: Int
    let specials: Int
    let specialGoal: Int
    var count: Int {
        [guests >= guestGoal, boxes >= 3, specials >= specialGoal].filter { $0 }.count
    }
    var complete: Bool { count == 3 }
}

extension District {
    var exterior: String { "front-\(art)" }
    var prize: OutdoorItem { [.palm, .roses, .lemonade, .coffee, .fountain][id] }
    var servingGoal: Int { [18, 25, 30, 38, 45][id] }
    var featureGoal: Int { [8, 13, 18, 23, 28][id] }
}

extension Bakery {
    func bakeryName(_ l: Language) -> String {
        street?.name ?? l("Honeydune Bakery", "مخبز هاني ديون")
    }

    func shopfront(_ site: District) -> Storefront {
        street?.layouts[site.id] ?? Storefront()
    }

    func stars(at site: District) -> ShopStars {
        ShopStars(guests: localServed[site.id], guestGoal: site.servingGoal,
                  boxes: packingSlip(site).shipped, specials: street?.specials[site.id] ?? 0,
                  specialGoal: site.featureGoal)
    }

    var threeStarShops: Int {
        District.allCases.prefix(branches).filter { stars(at: $0).complete }.count
    }

    var starTotal: Int {
        District.allCases.prefix(branches).reduce(0) { $0 + stars(at: $1).count }
    }

    func owns(_ item: OutdoorItem) -> Bool {
        if let site = item.origin { return site.id < branches && stars(at: site).complete }
        return item.price == 0 || street?.owned.contains(item) == true
    }

    @discardableResult
    mutating func rename(_ label: String) -> Bool {
        let cleaned = ShopStreet.signText(label)
        guard !awaitingChoice, !cleaned.isEmpty || label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if street == nil { street = ShopStreet() }
        street?.name = cleaned.isEmpty ? nil : cleaned
        return true
    }

    // Purchases unlock a piece for every location. Placement and removal are free.
    @discardableResult
    mutating func decorate(_ site: District, side: FrontSide, with item: OutdoorItem?, buying: Bool = false) -> Bool {
        guard !awaitingChoice, site.id < branches else { return false }
        if let item, !owns(item) {
            guard buying, let price = item.price, coins >= price else { return false }
            coins -= price
            if street == nil { street = ShopStreet() }
            street?.owned.insert(item)
        }
        if street == nil { street = ShopStreet() }
        var layout = shopfront(site)
        layout[side] = item
        street?.layouts[site.id] = layout
        return true
    }

    @discardableResult
    mutating func invite(_ guest: Regular?, to site: District) -> Bool {
        guard !awaitingChoice, site.id < branches else { return false }
        if let guest, album.cookie(for: guest) == nil { return false }
        if street == nil { street = ShopStreet() }
        var layout = shopfront(site)
        layout.friend = guest
        street?.layouts[site.id] = layout
        return true
    }

    mutating func countSpecialty(_ order: Order) {
        guard order.treats.contains(district.specialty) else { return }
        if street == nil { street = ShopStreet() }
        street?.specials[district.id, default: 0] += 1
    }
}

