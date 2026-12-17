import StoreKit
import SwiftUI

struct NoAdsPage: View {
    let desk: Counter
    private var store: PatronPass { desk.pass }
    private var l: Language { desk.l }
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(spacing: 18) {
            if !type.isAccessibilitySize {
                ZStack {
                    Painting("friend0", 108).rotationEffect(.degrees(-8)).offset(x: -42)
                    Painting("friend4", 103).rotationEffect(.degrees(8)).offset(x: 44)
                    Painting("crown", 64).offset(y: -56)
                }
                .frame(height: 148)
                .accessibilityHidden(true)
            }
            Text(headline).font(.title2.weight(.black))
                .accessibilityAddTraits(.isHeader)
            Text(l("No banners or breaks between shifts. Collect the same bonuses without watching a video.",
                   "لا لافتات ولا إعلانات بين الورديات. استلم نفس المكافآت دون مشاهدة مقاطع."))
                .font(.body.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            if store.storeEnabled {
                if !store.owned {
                    if let price = store.price {
                        VStack(spacing: 12) {
                            WarmButton(title: l("Remove Ads · \(price)", "إزالة الإعلانات · \(price)"), art: "crown", shade: .honey) {
                                Task { await store.purchase() }
                            }
                            .accessibilityIdentifier("store.buy")
                            .disabled(store.busy || store.status == .pending || desk.ads.takingOver)
                            Text(l("One purchase covers both games.", "شراء واحد للعبتين."))
                                .font(.subheadline.weight(.bold))
                        }
                    } else if store.busy || !store.hasCheckedEntitlement {
                        ProgressView(l("Checking price", "نتحقق من السعر"))
                    } else {
                        WarmButton(title: l("Check price again", "إعادة التحقق من السعر"), shade: .butter) {
                            Task { await store.refreshPrice() }
                        }.accessibilityIdentifier("store.refresh")
                    }
                } else {
                    Label(l("Ads removed", "تمت إزالة الإعلانات"), systemImage: "checkmark.seal.fill")
                        .font(.title3.weight(.bold)).foregroundStyle(Color.mintLeaf)
                        .accessibilityIdentifier("store.owned")
                }
                if store.busy { ProgressView() }
                if let note {
                    Text(note).font(.callout.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("store.status")
                        .onAppear { AccessibilityNotification.Announcement(note).post() }
                }
                Button(l("Restore Purchases", "استعادة المشتريات")) {
                    Task { await store.restore() }
                }
                .font(.headline).foregroundStyle(Color.mintLeaf)
                .frame(minHeight: 48).accessibilityIdentifier("store.restore")
                .disabled(store.busy || desk.ads.takingOver)
                #if DEBUG && targetEnvironment(simulator)
                Text("Local StoreKit test • No charge").font(.footnote.weight(.bold))
                #endif
            } else if desk.canPreviewPass {
                VStack(spacing: 14) {
                    Text(l("The planned US price is $1.99 once. Try it here for free. This preview makes no purchase.",
                           "السعر المقترح في أمريكا ١٫٩٩ دولار مرة واحدة. جرّب الميزة هنا مجانًا دون أي عملية شراء."))
                        .font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                    WarmButton(title: desk.adFree ? l("Turn test ads back on", "تشغيل الإعلانات التجريبية")
                               : l("Try without ads", "جرّب دون إعلانات مجانًا"), art: "crown", shade: .honey) {
                        desk.prefs.previewAdFree = !desk.adFree
                        desk.feedback(.reward)
                    }.accessibilityIdentifier("store.preview")
                }
                .padding(18).enamel(.white)
            } else {
                Text(l("Purchases are unavailable in this build.", "المشتريات غير متاحة في هذا الإصدار."))
                    .font(.callout)
            }
            Button(l("Back to the game", "العودة للعبة")) { desk.dismissPage() }
                .frame(maxWidth: .infinity, minHeight: 48).font(.headline)
                .buttonStyle(Press()).accessibilityIdentifier("store.return")
        }
        .multilineTextAlignment(.center)
    }

    private var headline: String {
        if desk.adFree {
            return store.owned ? l("The kitchen is ad-free", "مطبخك بلا إعلانات")
                : l("Ad-free preview is on", "المعاينة دون إعلانات مفعّلة")
        }
        return l("Play without ads", "وقت أكثر للأشياء الحلوة")
    }

    private var note: String? {
        switch store.status {
        case .idle, .purchased: nil
        case .pending: l("Waiting for purchase approval.", "بانتظار الموافقة على الشراء.")
        case .cancelled: l("Cancelled. No changes were made.", "ألغيت العملية دون أي تغييرات.")
        case .unavailable: l("The App Store is unavailable. Try again later.", "متجر التطبيقات غير متاح. حاول لاحقًا.")
        case .unverified: l("We couldn’t verify this purchase. Try restoring it.", "تعذّر التحقق من عملية الشراء. جرّب استعادتها.")
        case .restored: l("Purchase restored.", "استعدنا عملية الشراء.")
        case .nothingToRestore: l("No previous purchase found for this Apple Account.", "لم نجد عملية شراء لهذا الحساب في Apple.")
        case .revoked: l("This purchase is no longer active.", "هذه الميزة لم تعد فعالة.")
        }
    }
}

