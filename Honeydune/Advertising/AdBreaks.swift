import Foundation

/// Counts active play only. No splash, resume, or timer-triggered interstitial.
/// Called solely on the receipt transition, and only for an already-loaded ad.
struct AdBreaks {
    static let minimumPlay: TimeInterval = 105
    static let minimumServed = 6
    private var played: TimeInterval = 0
    private var started: TimeInterval?
    private var baseline: Int?
    private var lastBreak: Int?

    mutating func setPlaying(_ active: Bool, now: TimeInterval, served: Int) {
        if baseline == nil { baseline = served }
        if active {
            if started == nil { started = now }
        } else if let started {
            played += max(0, now - started)
            self.started = nil
        }
    }

    mutating func reset(now: TimeInterval, served: Int) {
        played = 0
        baseline = served
        if started != nil { started = now }
    }

    mutating func finished(day: Int, served: Int, now: TimeInterval) {
        lastBreak = day
        reset(now: now, served: served)
    }

    func allows(_ game: Bakery, now: TimeInterval) -> Bool {
        guard let started, let baseline, game.day > 1, game.awaitingChoice, game.day != lastBreak,
              game.served - baseline >= Self.minimumServed,
              game.bonuses?.contains(.closing) != true else { return false }
        return played + max(0, now - started) >= Self.minimumPlay
    }
}

struct RushBreaks {
    private(set) var seconds=0
    private(set) var plates=0
    private(set) var rounds=0
    private(set) var counted=0

    mutating func completed(_ receipt:KitchenReceipt, played:Int) {
        guard receipt.valid, receipt.id>counted else {return}
        counted=receipt.id
        seconds=min(3600,seconds+max(0,min(played,600)))
        plates=min(10_000,plates+receipt.served)
        rounds=min(100,rounds+1)
    }
    mutating func shown() {
        seconds=0
        plates=0
        rounds=0
    }
    func allows(_ receipt:KitchenReceipt) -> Bool {
        receipt.team==nil && !receipt.extra && receipt.stars>0 && receipt.id==counted && rounds>=2 &&
            seconds>=Int(AdBreaks.minimumPlay) && plates>=AdBreaks.minimumServed
    }
}

enum VideoResult: Equatable { case earned, skipped, unavailable }

/// There is one owner for a full screen presentation. An ad can send several
/// different signals, and a late callback must never affect the next ad.
@MainActor
final class AdPresentation {
    let ad: AnyObject
    private var onReward: (() -> Void)?
    private var onClose: ((VideoResult) -> Void)?
    private var earned = false

    init(ad: AnyObject, onReward: (() -> Void)?, onClose: @escaping (VideoResult) -> Void) {
        self.ad = ad
        self.onReward = onReward
        self.onClose = onClose
    }

    func award() {
        guard onClose != nil, let onReward else { return }
        self.onReward = nil
        earned = true
        onReward()
    }

    func finish(failed: Bool) {
        let completion = onClose
        onClose = nil
        onReward = nil
        completion?(earned ? .earned : (failed ? .unavailable : .skipped))
    }
}
