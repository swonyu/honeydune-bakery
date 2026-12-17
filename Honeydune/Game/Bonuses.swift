import Foundation

/// Only non-transferable game items. A bonus cannot be redeemed for money.
/// Each row on this list has a single punch on today's ticket.
enum BonusKind: String, Hashable, Codable, CaseIterable {
    case tips, trays, closing, team, box, voyage
}

enum BonusSource: Equatable {
    case tips, trays, closing, team(Int), box(BoxOrder), voyage(VoyageReceipt)

    var kind: BonusKind {
        switch self {
        case .tips: .tips
        case .trays: .trays
        case .closing: .closing
        case .team: .team
        case .box: .box
        case .voyage: .voyage
        }
    }
}

/// Freeze the advertised reward at the moment of consent. Ordinary team
/// income and oven completions can continue while an ad is on the screen.
struct BakeryBonus: Equatable {
    let day: Int
    let kind: BonusKind
    let coins: Int
    fileprivate let branch: District

    fileprivate init(day: Int, kind: BonusKind, coins: Int, branch: District) {
        self.day = day
        self.kind = kind
        self.coins = coins
        self.branch = branch
    }
}

extension Bakery {
    func bonus(for source: BonusSource) -> BakeryBonus? {
        let slot = source.kind
        guard bonuses?.contains(slot) != true else { return nil }
        let amount: Int
        switch source {
        case .tips:
            guard served > 0, !awaitingChoice else { return nil }
            amount = 35 + 25 * (branches - 1)
        case .trays:
            guard served > 0, !awaitingChoice,
                  available.contains(where: { plates[$0.id].stock < capacity }) else { return nil }
            amount = 0
        case .closing:
            guard awaitingChoice else { return nil }
            amount = closingReward
        case .team(let earnings):
            guard passiveRate > 0, earnings > 0, earnings <= earned else { return nil }
            amount = earnings
        case .box(let box):
            let slip = packingSlip(district)
            guard box.district == district, box.number >= 0, box.number == slip.shipped - 1,
                  slip.lastDay == day else { return nil }
            amount = box.reward
        case .voyage(let receipt):
            guard crowned, receipt.day == day, receipt.payout > 0, port.completed[receipt.trip.id] == receipt.path,
                  !receipt.newPearl || port.foundPearl(receipt.trip) else { return nil }
            amount = receipt.payout
        }
        return BakeryBonus(day: day, kind: slot, coins: amount, branch: district)
    }

    /// Idempotent across duplicate completion callbacks and restarts. This is
    /// the same local save transaction as the related stock or coin change.
    @discardableResult
    mutating func redeem(_ bonus: BakeryBonus) -> Bool {
        guard day == bonus.day, district == bonus.branch,
              bonuses?.contains(bonus.kind) != true else { return false }
        if bonus.kind == .trays {
            for item in available {
                if plates[item.id].batch != nil {
                    batches += 1
                    plates[item.id].batch = nil
                }
                plates[item.id].stock = capacity
            }
        } else {
            earn(bonus.coins)
        }
        if bonuses == nil { bonuses = [] }
        bonuses?.insert(bonus.kind)
        return true
    }
}
