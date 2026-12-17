import Foundation

struct ServiceRecord: Codable, Equatable, Sendable {
    var stars = 0
    var score = 0
    var served = 0
    var longestChain = 0
    var shifts = 0
    var valid: Bool {
        (0...3).contains(stars) && (0...1_000_000).contains(score) &&
        (0...1000).contains(served) && (0...served).contains(longestChain) &&
        (0...1_000_000_000).contains(shifts) && (stars==0 || (shifts>0 && served>0 && score>0)) &&
        (shifts>0 || (score==0 && served==0 && longestChain==0))
    }
}

struct KitchenReceipt: Codable, Equatable, Sendable, Identifiable {
    let id: Int
    let kitchen: Int
    let served: Int
    let score: Int
    let chain: Int
    let links: Int
    let stars: Int
    let tips: Int
    let daily: Int?
    var extra = false
    var team:Bool?

    var valid: Bool {
        guard team == nil || (team == true && daily == nil && !extra) else {return false}
        return (1...1_000_000_000).contains(id) && (1...RushLedger.count).contains(kitchen) &&
        (0...1000).contains(served) && (0...1_000_000).contains(score) &&
        (0...served).contains(chain) && (0...served).contains(links) &&
        (0...3).contains(stars) && (0...420).contains(tips) &&
        ((served==0 && score==0 && tips==0 && stars==0 && !extra) || (served>0 && score>0 && tips>0)) &&
        (daily.map { (-10_000_000...10_000_000).contains($0) } ?? true)
    }
}

struct DailyRun: Codable, Equatable, Sendable {
    var date: Int
    var score: Int
    var kitchen: Int
    var served: Int
}

struct RushLedger: Codable, Equatable, Sendable {
    static let count = 30
    var stages = Array(repeating:ServiceRecord(),count:Self.count)
    var last: KitchenReceipt?
    var today: DailyRun?
    var teamRecord:ServiceRecord?
    var totalDishes = 0
    var totalLinked = 0
    var lifetimeTips = 0
    var finished: Int { last?.id ?? 0 }
    var latest: Int { min(Self.count,stages.prefix { $0.stars>0 }.count+1) }
    var cleared: Int { stages.prefix { $0.stars>0 }.count }
    var stars: Int { stages.reduce(0) { $0+$1.stars } }

    func record(_ id:Int) -> ServiceRecord {
        guard (1...stages.count).contains(id) else { return ServiceRecord() }
        return stages[id-1]
    }
    func allows(_ id:Int) -> Bool { id>0 && id<=latest }

    /// Only the first solo clear opens a postcard. No new save fields needed.
    func milestone(for receipt:KitchenReceipt) -> String? {
        guard receipt.team != true,receipt.daily == nil,receipt.stars>0,allows(receipt.kitchen) else {return nil}
        let prior=record(receipt.kitchen).stars
        if stars<90 && stars-prior+receipt.stars==90 {return "All 90 stars!"}
        guard prior==0,receipt.kitchen.isMultiple(of:6) else {return nil}
        if receipt.kitchen==Self.count {return "All 30 cleared!"}
        guard let next=District(rawValue:receipt.kitchen/6) else {return nil}
        return "\(next.name.english) is open!"
    }

    var valid: Bool {
        guard stages.count==Self.count, stages.allSatisfy(\.valid),
              (0...1_000_000_000_000).contains(totalDishes), (0...totalDishes).contains(totalLinked),
              (0...1_000_000_000_000).contains(lifetimeTips),
              let last, last.valid, last.served<=totalDishes, last.links<=totalLinked, last.tips<=lifetimeTips,
              stages.reduce(0,{$0+$1.shifts})<=finished else { return false }
        if let today {
            guard (-10_000_000...10_000_000).contains(today.date),
                  (0...1_000_000).contains(today.score), (1...Self.count).contains(today.kitchen),
                  (0...1000).contains(today.served), today.served<=totalDishes else { return false }
        }
        if let teamRecord {
            let solo=stages.reduce(0,{$0+$1.shifts})
            guard teamRecord.valid,teamRecord.shifts>0,solo+teamRecord.shifts<=finished,
                  teamRecord.served<=totalDishes else {return false}
        }
        if last.team == true {
            guard let teamRecord,teamRecord.score>=last.score,teamRecord.served>=last.served,
                  teamRecord.stars>=last.stars,teamRecord.longestChain>=last.chain else {return false}
        } else if let date=last.daily {
            guard let today, today.date==date, today.kitchen==last.kitchen, today.score>=last.score else {return false}
        } else {
            let best=record(last.kitchen)
            guard best.shifts>0,best.score>=last.score,best.stars>=last.stars,best.served>=last.served else {return false}
        }
        return stages.dropFirst(latest).allSatisfy { $0.shifts==0 }
    }

    /// Changes once a day at 00:00 UTC. The challenge uses a separate
    /// scoreboard so an advanced guest kitchen cannot skip story levels.
    static func dateKey(at date:Date = .now) -> Int {
        let value=floor(date.timeIntervalSince1970/86_400)
        return value.isFinite ? Int(min(10_000_000,max(-10_000_000,value))):0
    }
    static func dailyKitchen(on date:Int) -> Int {
        let offset=((date%29)*17+29*17)%29
        return 2+offset
    }
}

extension Bakery {
    var career: RushLedger { rush ?? RushLedger() }

    @discardableResult
    mutating func credit(_ receipt:KitchenReceipt) -> Bool {
        var book=career
        guard receipt.valid, receipt.id==book.finished+1, !receipt.extra else {return false}
        if receipt.team==true {
            // A pair shares a score. Solo progression is deliberately separate.
            var best=book.teamRecord ?? ServiceRecord()
            best.score=max(best.score,receipt.score)
            best.stars=max(best.stars,receipt.stars)
            best.served=max(best.served,receipt.served)
            best.longestChain=max(best.longestChain,receipt.chain)
            best.shifts+=1
            book.teamRecord=best
        } else if let day=receipt.daily {
            guard RushLedger.dailyKitchen(on:day)==receipt.kitchen else {return false}
            if book.today?.date != day || (book.today?.score ?? -1)<receipt.score {
                book.today=DailyRun(date:day,score:receipt.score,kitchen:receipt.kitchen,served:receipt.served)
            }
        } else {
            guard book.allows(receipt.kitchen) else {return false}
            var best=book.record(receipt.kitchen)
            best.stars=max(best.stars,receipt.stars)
            best.score=max(best.score,receipt.score)
            best.served=max(best.served,receipt.served)
            best.longestChain=max(best.longestChain,receipt.chain)
            best.shifts+=1
            book.stages[receipt.kitchen-1]=best
        }
        book.last=receipt
        book.totalDishes+=receipt.served
        book.totalLinked+=receipt.links
        book.lifetimeTips+=receipt.tips
        guard book.valid else {return false}
        rush=book
        earn(receipt.tips)
        return true
    }

    /// A bonus is tied to the exact saved receipt. The ad-free shortcut
    /// and video callback go through this same once-only operation.
    @discardableResult
    mutating func extraTips(for receipt:KitchenReceipt) -> Bool {
        guard var book=rush, receipt.team == nil, !receipt.extra, book.last==receipt, receipt.tips>0 else {return false}
        book.last?.extra=true
        book.lifetimeTips+=receipt.tips
        guard book.valid else {return false}
        rush=book
        earn(receipt.tips)
        return true
    }
}

