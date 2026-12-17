import Foundation
import Observation
import UIKit
@preconcurrency import GoogleMobileAds
import UserMessagingPlatform

/// One ad session per bakery window. The app never waits for inventory to play.
/// Network requests are gated by UMP and by a complete, matching set of units.
@MainActor @Observable
final class BakeryAds: NSObject {
    enum Status { case off, checking, offline, ready }
    private(set) var status: Status = .off
    private(set) var privacyRequired = false
    private(set) var privacyFailed = false
    private(set) var current: AdPresentation?
    private(set) var bannerInFront = false
    private(set) var lastAd: String?
    private(set) var reward: RewardedAd?
    private var interstitial: InterstitialAd?
    private var active = false
    private var permitted = false
    private var baking = false
    private var progress = 0
    private var checkingPrivacy = false {
        didSet { updateAdClock() }
    }
    private var started = false
    private let settings: AdSettings?
    private var muted = true
    let banner = BakeryBanner()

    @ObservationIgnored private var rotation = AdBreaks()
    @ObservationIgnored private var service = RushBreaks()
    @ObservationIgnored private var checkingConsent = false
    @ObservationIgnored private var inventoryID = 0
    @ObservationIgnored private var consentAttempt = Date.distantPast
    @ObservationIgnored private var rewardAttempt = Date.distantPast
    @ObservationIgnored private var breakAttempt = Date.distantPast
    @ObservationIgnored private var rewardLoading = false
    @ObservationIgnored private var breakLoading = false
    @ObservationIgnored private var rewardDate = Date.distantPast
    @ObservationIgnored private var breakDate = Date.distantPast
    @ObservationIgnored private var watchingDay = 0
    @ObservationIgnored private var watchingServed = 0
    private static let freshFor: TimeInterval = 50 * 60

    override init() {
        #if HONEYDUNE_PUBLISHER && !DEBUG && !targetEnvironment(simulator)
        let allowLive = true
        #else
        let allowLive = false
        #endif
        #if DEBUG
        let process = ProcessInfo.processInfo
        if (process.arguments.contains("-uitest") && !process.arguments.contains("-sampleAds"))
            || (process.environment["XCTestConfigurationFilePath"] != nil && !process.arguments.contains("-sampleAds")) {
            settings = nil
        } else {
            settings = AdSettings(info: Bundle.main.infoDictionary ?? [:], allowLive: allowLive)
        }
        #else
        settings = AdSettings(info: Bundle.main.infoDictionary ?? [:], allowLive: allowLive)
        #endif
        super.init()
    }

    var sample: Bool { settings?.mode == .sample }
    var takingOver: Bool { current != nil || checkingPrivacy || bannerInFront }
    var hasReward: Bool { reward != nil && canShow }
    var canShow: Bool { canLoad && !takingOver }
    private var canLoad: Bool {
        permitted && status == .ready && active && ConsentInformation.shared.canRequestAds
    }

    private func updateAdClock() {
        rotation.setPlaying(permitted && active && baking && !takingOver, now: Counter.now, served: progress)
    }

    func setActive(_ value: Bool, served: Int, permitted allow: Bool = true, baking: Bool = true) {
        active = value
        self.baking = baking
        progress = served
        let changed = permitted != allow
        permitted = allow
        updateAdClock()
        guard allow else {
            if changed {
                discardInventory()
                status = .off
                consentAttempt = .distantPast
            }
            return
        }
        guard active, settings != nil, !takingOver else { return }
        if !started || status != .ready {
            if Date.now.timeIntervalSince(consentAttempt) >= 60 { requestPermission() }
        } else {
            refresh()
        }
    }

    func setMuted(_ value: Bool) {
        muted = value
        if started { MobileAds.shared.isApplicationMuted = muted }
    }

    func resetBreaks(served: Int) {
        progress = served
        service = RushBreaks()
        rotation.reset(now: Counter.now, served: served)
    }

    func requestPermission() {
        guard permitted, settings != nil, active, !takingOver, !checkingConsent else { return }
        checkingConsent = true
        status = .checking
        consentAttempt = .now
        privacyFailed = false
        Task { @MainActor [weak self] in
            guard let self else { return }
            let info = ConsentInformation.shared
            do {
                try await info.requestConsentInfoUpdate(with: RequestParameters())
                if info.formStatus == .available && info.consentStatus == .required {
                    guard active, permitted else {
                        checkingConsent = false
                        status = .offline
                        consentAttempt = .distantPast
                        return
                    }
                    checkingPrivacy = true
                }
                if permitted && active { try await ConsentForm.loadAndPresentIfRequired(from: nil) }
            } catch {
                // UMP may already hold a valid decision from a previous launch.
                // Recheck canRequestAds, and never treat an error as consent.
            }
            checkingPrivacy = false
            await applyConsent()
            checkingConsent = false
        }
    }

    func privacyOptions() {
        guard privacyRequired, active, !takingOver, !checkingConsent else { return }
        checkingPrivacy = true
        privacyFailed = false
        status = .checking
        discardInventory()
        Task { @MainActor [weak self] in
            guard let self else { return }
            do { try await ConsentForm.presentPrivacyOptionsForm(from: nil) }
            catch { privacyFailed = true }
            await applyConsent()
            checkingPrivacy = false
        }
    }

    private func applyConsent() async {
        let info = ConsentInformation.shared
        privacyRequired = info.privacyOptionsRequirementStatus == .required
        guard permitted else { status = .off; return }
        guard info.canRequestAds else {
            discardInventory()
            status = .offline
            return
        }
        if !started {
            let sdk = MobileAds.shared
            let policy = sdk.requestConfiguration
            policy.publisherPrivacyPersonalizationState = .disabled
            policy.coarseLocationCollectionEnabled = false
            policy.setPublisherFirstPartyIDEnabled(false)
            policy.maxAdContentRating = .general
            sdk.isApplicationMuted = muted
            sdk.disableSDKCrashReporting()
            sdk.disableMediationInitialization()
            _ = await sdk.start()
            started = true
        }
        guard permitted else { status = .off; return }
        status = .ready
        refresh()
    }

    private func discardInventory() {
        inventoryID += 1
        reward = nil
        interstitial = nil
        rewardLoading = false
        breakLoading = false
        rewardAttempt = .distantPast
        breakAttempt = .distantPast
        banner.clear()
    }

    func refresh() {
        guard canLoad, let settings else { return }
        let id = inventoryID
        if Date.now.timeIntervalSince(rewardDate) > Self.freshFor { reward = nil }
        if Date.now.timeIntervalSince(breakDate) > Self.freshFor { interstitial = nil }
        if reward == nil && !rewardLoading && Date.now.timeIntervalSince(rewardAttempt) >= 30 {
            rewardLoading = true
            rewardAttempt = .now
            Task { @MainActor [weak self] in
                guard let self, canLoad, id == inventoryID else {
                    if let self, id == inventoryID { self.rewardLoading = false }
                    return
                }
                let item = try? await RewardedAd.load(with: settings.rewardID, request: GoogleMobileAds.Request())
                guard id == inventoryID else { return }
                rewardLoading = false
                reward = item
                rewardDate = .now
            }
        }
        if interstitial == nil && !breakLoading && Date.now.timeIntervalSince(breakAttempt) >= 30 {
            breakLoading = true
            breakAttempt = .now
            Task { @MainActor [weak self] in
                guard let self, canLoad, id == inventoryID else {
                    if let self, id == inventoryID { self.breakLoading = false }
                    return
                }
                let item = try? await InterstitialAd.load(with: settings.breakID, request: GoogleMobileAds.Request())
                guard id == inventoryID else { return }
                breakLoading = false
                interstitial = item
                breakDate = .now
            }
        }
    }

    func loadBanner(width: CGFloat) {
        guard let settings, canShow else { return }
        banner.prepare(unit: settings.bannerID, width: width, host: self)
    }

    func record(_ identifier: String?) {
        if let identifier, !identifier.isEmpty { lastAd = identifier }
    }

    func setBannerInFront(_ value: Bool) {
        bannerInFront = value
        updateAdClock()
    }

    func canShowBreak(after game: Bakery) -> Bool {
        canShow && interstitial != nil && Date.now.timeIntervalSince(breakDate) <= Self.freshFor
            && rotation.allows(game, now: Counter.now)
    }

    func betweenShifts(game: Bakery, then proceed: @escaping () -> Void) {
        guard current == nil else { return }
        guard canShowBreak(after: game), let ad = interstitial else { proceed(); return }
        presentBreak(ad,game:game,then:proceed)
    }

    func recordShift(_ receipt:KitchenReceipt, seconds:Int) {
        service.completed(receipt,played:seconds)
        refresh()
    }

    func readyBetweenKitchens(_ receipt:KitchenReceipt) -> Bool {
        canShow && interstitial != nil && Date.now.timeIntervalSince(breakDate) <= Self.freshFor
            && service.allows(receipt)
    }

    func betweenKitchens(receipt:KitchenReceipt, game:Bakery, then proceed:@escaping () -> Void) {
        guard current == nil else { return }
        guard game.rush?.last==receipt,readyBetweenKitchens(receipt), let ad=interstitial else {
            proceed()
            return
        }
        presentBreak(ad,game:game,then:proceed)
    }

    private func presentBreak(_ ad: InterstitialAd,game:Bakery,then proceed:@escaping ()->Void) {
        interstitial = nil
        breakAttempt = .distantPast
        do { try ad.canPresent(from: nil) }
        catch { proceed(); refresh(); return }
        begin(ad, game: game, grant: nil, completion: { _ in proceed() })
        ad.fullScreenContentDelegate = self
        ad.present(from: nil)
    }

    func watch(game: Bakery, grant: @escaping () -> Void, completion: @escaping (VideoResult) -> Void) {
        guard canShow, let ad = reward, Date.now.timeIntervalSince(rewardDate) <= Self.freshFor else {
            completion(.unavailable)
            refresh()
            return
        }
        reward = nil
        rewardAttempt = .distantPast
        do { try ad.canPresent(from: nil) }
        catch { completion(.unavailable); refresh(); return }
        begin(ad, game: game, grant: grant, completion: completion)
        ad.fullScreenContentDelegate = self
        guard let activePresentation = current else { return }
        ad.present(from: nil) { [weak activePresentation] in
            activePresentation?.award()
        }
    }

    private func begin(_ ad: AnyObject, game: Bakery, grant: (() -> Void)?,
                       completion: @escaping (VideoResult) -> Void) {
        watchingDay = game.day
        watchingServed = game.served
        progress = game.served
        current = AdPresentation(ad: ad, onReward: grant, onClose: completion)
        updateAdClock()
    }

    private func finish(_ ad: FullScreenPresentingAd, failed: Bool) {
        guard let event = current, event.ad === (ad as AnyObject) else { return }
        current = nil
        service.shown()
        rotation.finished(day: watchingDay, served: watchingServed, now: Counter.now)
        updateAdClock()
        event.finish(failed: failed)
        refresh()
    }
}

extension BakeryAds: FullScreenContentDelegate {
    func adDidRecordImpression(_ ad: FullScreenPresentingAd) {
        record((ad as? RewardedAd)?.responseInfo.responseIdentifier ??
               (ad as? InterstitialAd)?.responseInfo.responseIdentifier)
    }

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        finish(ad, failed: false)
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        finish(ad, failed: true)
    }
}
