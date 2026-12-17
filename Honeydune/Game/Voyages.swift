import Foundation

enum Vessel: Int, CaseIterable, Identifiable {
    case lemon, dhow, bakery

    var id: Int { rawValue }
    var art: String { "skiff\(id)" }
    var price: Int { [1_200, 2_400, 4_800][id] }
    var name: Words {
        switch self {
        case .lemon: Words("Lemon Peel", "قشرة ليمون")
        case .dhow: Words("Morning Tide", "مدّ الصباح")
        case .bakery: Words("Lantern Bakery", "مخبز الفوانيس")
        }
    }
    var pitch: Words {
        switch self {
        case .lemon:
            Words("“My first boat crossed the fountain. This one’s got a sail. Think we could take Safi a croissant?”",
                  "«أول قارب لي عبر النافورة. هذا له شراع! وش رأيك نوصّل كرواسون لصافي؟»")
        case .dhow:
            Words("“We’re running out of space. Yesterday I had to hold a date bun under each wing.”",
                  "«ضاق علينا القارب. أمس اضطريت أشيل خبزة تمر تحت كل جناح!»")
        case .bakery:
            Words("“An oven on deck! Now they’ll smell the bread coming all the way from the shore.”",
                  "«فرن على المركب! الحين بيشمّون ريحة الخبز من الشاطئ قبل ما نوصل.»")
        }
    }
}

enum Voyage: Int, CaseIterable, Identifiable {
    case crumb, clocks, detour, window, ladder
    case fish, forks, mint, lighthouse, lantern
    case string, candle, postmark, bell, fountain

    var id: Int { rawValue }
    var number: Int { id + 1 }
    var puzzle: LagoonPuzzle { LagoonPuzzle.all[id] }
    var vessel: Vessel { Vessel(rawValue: id / 5) ?? .bakery }
    var next: Voyage? { Voyage(rawValue: id + 1) }
    var pay: Int {
        switch vessel {
        case .lemon: 150 + 30 * (id % 5)
        case .dhow: 350 + 40 * (id % 5)
        case .bakery: 700 + 60 * (id % 5)
        }
    }
    var bonus: Int { [60, 100, 180][vessel.id] }

    struct Delivery {
        let pickup: Int
        let guest: Int
        let food: Treat
        let customer: Regular
    }

    var deliveries: [Delivery] {
        zip(puzzle.pairs, manifest).map { pair, cargo in
            Delivery(pickup: pair.pickup, guest: pair.guest, food: cargo.1, customer: cargo.0)
        }
    }
}

struct Harbor: Codable, Equatable {
    var fleet = 0
    var completed: [Int: [Int]] = [:]
    var drafts: [Int: [Int]] = [:]

    var finished: Int { completed.count }
    var currentBoat: Vessel? { (1...3).contains(fleet) ? Vessel(rawValue: fleet - 1) : nil }
    var nextBoat: Vessel? { (0..<3).contains(fleet) && fleet * 5 == finished ? Vessel(rawValue: fleet) : nil }
    var nextTrip: Voyage? { (1...3).contains(fleet) && finished < fleet * 5 ? Voyage(rawValue: finished) : nil }
    var pearls: Int { Voyage.allCases.filter(foundPearl).count }
    var seenFountain: Bool { completed[Voyage.fountain.id] != nil }
    var necklace: Bool { pearls == Voyage.allCases.count }
    var income: Int { finished }

    func accessible(_ voyage: Voyage) -> Bool {
        fleet > voyage.vessel.id && voyage.id <= finished
    }

    func foundPearl(_ voyage: Voyage) -> Bool {
        completed[voyage.id]?.contains(voyage.puzzle.pearl) == true
    }

    func path(for voyage: Voyage) -> [Int] {
        drafts[voyage.id] ?? [voyage.puzzle.start]
    }

    // A recorded path is the receipt for its payment. This also makes it
    // possible to show the player their best chart after changing phones.
    func valid(in shop: Bakery) -> Bool {
        guard shop.crowned, shop.branches == 5, shop.localServed.last ?? 0 >= 24,
              (1...3).contains(fleet), (5 * (fleet - 1)...5 * fleet).contains(finished),
              Set(completed.keys) == Set(0..<finished), drafts.count <= fleet * 5 else { return false }
        for (id, path) in completed {
            guard let trip = Voyage(rawValue: id), trip.puzzle.completed(path) else { return false }
        }
        for (id, path) in drafts {
            guard let trip = Voyage(rawValue: id), accessible(trip),
                  path.count >= 2, trip.puzzle.accepts(path) else { return false }
        }
        return true
    }
}

struct VoyageReceipt: Hashable {
    let day: Int
    let trip: Voyage
    let path: [Int]
    let first: Bool
    let newPearl: Bool
    let betterChart: Bool
    let necklace: Bool
    var payout: Int { (first ? trip.pay : 0) + (newPearl ? trip.bonus : 0) }
}

extension Bakery {
    var port: Harbor { harbor ?? Harbor() }

    @discardableResult
    mutating func launch(_ boat: Vessel, now: TimeInterval) -> Bool {
        guard crowned, branches == 5, localServed.last ?? 0 >= 24, !awaitingChoice,
              boat == port.nextBoat, coins >= boat.price else { return false }
        settle(now: now)
        coins -= boat.price
        var changed = port
        changed.fleet += 1
        harbor = changed
        return true
    }

    @discardableResult
    mutating func recordRoute(_ path: [Int], for trip: Voyage) -> Bool {
        guard crowned, !awaitingChoice, port.accessible(trip), trip.puzzle.accepts(path) else { return false }
        harbor?.drafts[trip.id] = path.count > 1 ? path : nil
        return true
    }

    mutating func sail(_ trip: Voyage, path: [Int], now: TimeInterval) -> VoyageReceipt? {
        guard crowned, !awaitingChoice, port.accessible(trip),
              port.drafts[trip.id] == path, trip.puzzle.completed(path) else { return nil }

        // Pay staff at the old rate up to the last complete minute. Deliveries
        // can be replayed, but the first trip and each pearl are paid just once.
        settle(now: now)
        var changed = port
        let old = changed.completed[trip.id]
        let hadPearl = changed.foundPearl(trip)
        let found = path.contains(trip.puzzle.pearl)
        let improved = found == hadPearl && path.count < (old?.count ?? 0)
        if old == nil || (found && !hadPearl) || improved {
            changed.completed[trip.id] = path
        }
        changed.drafts[trip.id] = nil
        let receipt = VoyageReceipt(
            day: day, trip: trip, path: path, first: old == nil, newPearl: found && !hadPearl,
            betterChart: old != nil && improved, necklace: found && !hadPearl && changed.necklace
        )
        harbor = changed
        earn(receipt.payout)
        return receipt
    }
}
