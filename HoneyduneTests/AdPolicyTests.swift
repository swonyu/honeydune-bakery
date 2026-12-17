import XCTest
@testable import Honeydune

final class AdPolicyTests: XCTestCase {
    private var sample: [String: Any] {
        ["HoneyduneAdMode": "sample", "GADApplicationIdentifier": "ca-app-pub-3940256099942544~1458002511",
         "HoneyduneRewardID": "ca-app-pub-3940256099942544/1712485313",
         "HoneyduneBreakID": "ca-app-pub-3940256099942544/4411468910",
         "HoneyduneBannerID": "ca-app-pub-3940256099942544/2435281174"]
    }

    func testOnlyOfficialDemoUnitsAreUsedDuringDevelopment() throws {
        let expected = try XCTUnwrap(AdSettings(info: sample, allowLive: false))
        XCTAssertEqual(expected.mode, .sample)
        let defaults = try XCTUnwrap(Bundle.main.infoDictionary)
        if defaults["HoneyduneAdMode"] as? String == "sample" {
            XCTAssertEqual(AdSettings(info: defaults, allowLive: false), expected)
        } else {
            XCTAssertNil(AdSettings(info: defaults, allowLive: false))
        }
        XCTAssertTrue(defaults["GADDelayAppMeasurementInit"] as? Bool == true)
        XCTAssertNil(defaults["NSUserTrackingUsageDescription"])
        for key in sample.keys {
            var missing = sample
            missing.removeValue(forKey: key)
            XCTAssertNil(AdSettings(info: missing, allowLive: false))
            var wrong = sample
            wrong[key] = "live"
            XCTAssertNil(AdSettings(info: wrong, allowLive: true))
        }
    }

    func testPublisherBuildRequiresMatchingUniqueCompleteUnitsAndExplicitPermission() throws {
        let values: [String: Any] = [
            "HoneyduneAdMode": "live", "GADApplicationIdentifier": "ca-app-pub-1111222233334444~5555666677",
            "HoneyduneRewardID": "ca-app-pub-1111222233334444/7777666655",
            "HoneyduneBreakID": "ca-app-pub-1111222233334444/7777666656",
            "HoneyduneBannerID": "ca-app-pub-1111222233334444/7777666657"]
        XCTAssertNil(AdSettings(info: values, allowLive: false))
        XCTAssertEqual(AdSettings(info: values, allowLive: true)?.mode, .live)
        for bad in ["", "ca-app-pub-1111222233334444/7777666656",
                    "ca-app-pub-1111222233334444/777766665七", "ca-app-pub-1111222233334444/7777666657\n",
                    "ca-app-pub-1111222233334444~7777666657", "ca-app-pub-1111222233334400/7777666657",
                    "ca-app-pub-3940256099942544/2435281174"] {
            var malformed = values
            malformed["HoneyduneBannerID"] = bad
            XCTAssertNil(AdSettings(info: malformed, allowLive: true))
        }
    }

    private func shift(_ day: Int, _ served: Int, complete: Bool = true) -> Bakery {
        var bakery = Bakery(now: 0)
        bakery.day = day
        bakery.served = served
        bakery.dayServed = complete ? bakery.dayGoal : 0
        return bakery
    }

    func testOnlyAtClosedShiftAfterMeaningfulPlayAndNeverOnFirstDayOrReturn() {
        var policy = AdBreaks()
        let second = shift(2,20)
        XCTAssertFalse(policy.allows(second, now: 500))
        policy.setPlaying(true, now: 1, served: 0)
        XCTAssertFalse(policy.allows(shift(1,8), now: 500))
        XCTAssertFalse(policy.allows(shift(2,9,complete:false), now: 500))
        XCTAssertFalse(policy.allows(second, now: 105))
        XCTAssertTrue(policy.allows(second, now: 106))
        policy.finished(day: 2, served: 20, now: 113)
        XCTAssertFalse(policy.allows(second, now: 700))
        XCTAssertFalse(policy.allows(shift(3,25), now: 300))
        XCTAssertFalse(policy.allows(shift(3,34), now: 217))
        XCTAssertTrue(policy.allows(shift(3,34), now: 218))
        var getBack = AdBreaks()
        getBack.setPlaying(true, now: 1, served: 20)
        XCTAssertFalse(getBack.allows(second, now: 500))
    }

    func testInactiveTimeClockReversalAndOtherVideosDontAdvanceToAnotherBreak() {
        var schedule = AdBreaks()
        var second = shift(2,20)
        schedule.setPlaying(true, now: 0, served: 7)
        schedule.setPlaying(false, now: 50, served: 9)
        XCTAssertFalse(schedule.allows(second, now: 4_000))
        schedule.setPlaying(true, now: 4_000, served: 9)
        XCTAssertFalse(schedule.allows(second, now: 3_000))
        XCTAssertFalse(schedule.allows(second, now: 4_054))
        XCTAssertTrue(schedule.allows(second, now: 4_055))
        second.bonuses = [.closing]
        XCTAssertFalse(schedule.allows(second, now: 5_000))
        second.bonuses = nil
        schedule.finished(day: 2, served: 10, now: 5_000)
        XCTAssertFalse(schedule.allows(second, now: 6_000))
    }

    @MainActor func testOnlyEarnedCallbackCreditsAndLateCallbacksCannotPayTwice() {
        for didEarn in [true, false] {
            var credits = 0
            var results: [VideoResult] = []
            let event = AdPresentation(ad: NSObject(), onReward: { credits += 1 }, onClose: { results.append($0) })
            if didEarn { event.award(); event.award() }
            XCTAssertEqual(credits, didEarn ? 1 : 0)
            event.finish(failed: false)
            event.finish(failed: true)
            event.award()
            XCTAssertEqual(results, [didEarn ? .earned : .skipped])
            XCTAssertEqual(credits, didEarn ? 1 : 0)
        }
        var failed = [VideoResult]()
        let unavailable = AdPresentation(ad: NSObject(), onReward: { XCTFail("No reward for a failed video") },
                                         onClose: { failed.append($0) })
        unavailable.finish(failed: true)
        unavailable.award()
        XCTAssertEqual(failed,[.unavailable])
    }
}
