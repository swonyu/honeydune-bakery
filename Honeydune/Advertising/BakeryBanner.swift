import SwiftUI
@preconcurrency import GoogleMobileAds

/// A single adaptive banner follows the player between reference pages.
/// The counter and the drawing, packing and navigation games never host it.
@MainActor @Observable
final class BakeryBanner: NSObject, BannerViewDelegate {
    private(set) var view: BannerView?
    private(set) var available = false
    private(set) var width: CGFloat = 0
    @ObservationIgnored private var lastAttempt = Date.distantPast
    @ObservationIgnored private var received = Date.distantPast
    @ObservationIgnored private var attempts = 0
    @ObservationIgnored private weak var host: BakeryAds?

    func clear() {
        view?.delegate = nil
        view?.removeFromSuperview()
        view = nil
        available = false
        lastAttempt = .distantPast
        received = .distantPast
        attempts = 0
    }

    func prepare(unit: String, width: CGFloat, host: BakeryAds) {
        guard width >= 320 else { return }
        if self.width == width {
            if available && Date.now.timeIntervalSince(received) >= 50 * 60 {
                clear()
            } else {
                let delay = TimeInterval(min(180,45 << min(2,max(0,attempts-1))))
                guard view == nil && Date.now.timeIntervalSince(lastAttempt) >= delay else { return }
            }
        } else {
            clear()
        }
        self.host = host
        self.width = width
        lastAttempt = .now
        attempts = min(3,attempts+1)
        let ad = BannerView(adSize: largeAnchoredAdaptiveBanner(width: width))
        ad.adUnitID = unit
        ad.delegate = self
        view = ad
        ad.load(GoogleMobileAds.Request())
    }

    func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        if bannerView === view {
            received = .now
            attempts = 0
            available = true
        }
    }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        guard bannerView === view, !available else { return }
        bannerView.delegate = nil
        view = nil
    }

    func bannerViewDidRecordImpression(_ bannerView: BannerView) {
        host?.record(bannerView.responseInfo?.responseIdentifier)
    }

    func bannerViewWillPresentScreen(_ bannerView: BannerView) { host?.setBannerInFront(true) }
    func bannerViewDidDismissScreen(_ bannerView: BannerView) { host?.setBannerInFront(false) }
}

private struct BannerFrame: UIViewRepresentable {
    let ad: BannerView
    func makeUIView(context: Context) -> UIView { UIView() }

    func updateUIView(_ box: UIView, context: Context) {
        guard ad.superview !== box else { return }
        box.subviews.forEach { $0.removeFromSuperview() }
        ad.removeFromSuperview()
        ad.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(ad)
        NSLayoutConstraint.activate([
            ad.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            ad.centerYAnchor.constraint(equalTo: box.centerYAnchor)
        ])
    }
}

struct SponsorFooter: View {
    let ads: BakeryAds
    let l: Language
    let size: CGSize

    var body: some View {
        let width = min(floor(size.width), 468)
        let banner = ads.banner
        if width >= 320, size.height >= 548, ads.status == .ready {
            let adHeight = largeAnchoredAdaptiveBanner(width: width).size.height
            if adHeight + 30 < size.height * 0.30 {
                VStack(spacing: 0) {
                    if banner.width == width, let view = banner.view {
                        Text(l("Advertisement", "إعلان"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.caramel)
                            .padding(.vertical, 8)
                            .accessibilityAddTraits(.isHeader)
                        Color.clear
                            .frame(width: width, height: adHeight)
                            .overlay {
                                if banner.available { BannerFrame(ad: view) }
                            }
                    }
                }
                .frame(maxWidth: .infinity)
                .background(Color.white)
                .overlay(alignment: .top) { Divider() }
                .task(id: ads.canShow ? width : 0) {
                    while !Task.isCancelled && ads.canShow {
                        ads.loadBanner(width: width)
                        do { try await Task.sleep(for: .seconds(45)) }
                        catch { return }
                    }
                }
            }
        }
    }
}
