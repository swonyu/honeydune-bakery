import SwiftUI
import SafariServices

struct AdPrivacyPage: View {
    let desk: Counter
    @State private var link: Destination?
    private var ads: BakeryAds { desk.ads }
    private var l: Language { desk.l }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if ads.sample {
                Label(l("Only test ads are enabled", "الإعلانات التجريبية فقط مفعّلة"), systemImage: "testtube.2")
                    .font(.headline.weight(.heavy)).foregroundStyle(Color.mintLeaf)
            }

            Text(l("Seen an inappropriate ad?", "ظهر لك إعلان غير مناسب؟"))
                .font(.title3.weight(.heavy)).accessibilityAddTraits(.isHeader)
            Text(l("Use the ad’s info icon to report it, or open Google’s report form here. Include the advertiser and what you saw. You decide what to send.",
                   "استخدم رمز المعلومات في الإعلان للإبلاغ عنه أو افتح نموذج Google من هنا. اذكر اسم المعلن وما شاهدته. أنت تختار ما ترسله."))
            if let identifier = ads.lastAd {
                VStack(alignment: .leading, spacing: 3) {
                    Text(l("Last ad reference", "مرجع آخر إعلان")).font(.subheadline.weight(.bold))
                    Text(verbatim: identifier).font(.footnote.monospaced())
                        .textSelection(.enabled)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
            WarmButton(title: l("Report an ad to Google", "إبلاغ Google عن إعلان")) { link = .report }
                .accessibilityIdentifier("ad.report")
            Divider()
            Text(l("How ads are chosen", "كيف نختار الإعلانات"))
                .font(.title3.weight(.heavy)).accessibilityAddTraits(.isHeader)
            Text(l("We ask Google AdMob for general-audience, nonpersonalized ads. Ad selection can use the game, the ad slot, language, device type and a rough region from your IP address. Use the ad’s info icon for details.",
                   "نطلب من Google AdMob إعلانات غير مخصّصة تناسب الجمهور العام. قد يعتمد الاختيار على اللعبة ومكان الإعلان واللغة ونوع الجهاز والمنطقة التقريبية من عنوان الإنترنت. تجد التفاصيل في رمز المعلومات بالإعلان."))
            Text(l("Google may process IP addresses, device identifiers, ad interactions and diagnostics to deliver and measure ads and prevent fraud. Honeydune does not request tracking or location permission.",
                   "قد تعالج Google عنوان الإنترنت ومعرّفات الجهاز والتفاعل مع الإعلانات وبيانات التشخيص لعرض الإعلانات وقياس أدائها ومنع الاحتيال. لا تطلب هاني ديون إذن التتبع أو الموقع."))
            if ads.privacyRequired {
                WarmButton(title: l("Privacy choices", "خيارات الخصوصية")) { ads.privacyOptions() }
                    .disabled(ads.takingOver || ads.status == .checking)
                    .accessibilityIdentifier("ad.choices")
            }
            if ads.privacyFailed {
                Text(l("Couldn’t open privacy choices. Try again later.", "تعذّر فتح خيارات الخصوصية. حاول لاحقًا."))
                    .foregroundStyle(Color.cherry)
            }
            if ads.status == .offline {
                WarmButton(title: l("Retry ad connection", "إعادة الاتصال بخدمة الإعلانات"), shade: .butter) {
                    ads.requestPermission()
                }.accessibilityIdentifier("ad.retry")
            }
            WarmButton(title: l("How Google uses data", "كيف تستخدم Google البيانات"), shade: .butter) { link = .google }
                .accessibilityIdentifier("ad.info")
            Divider()
            Text(l("Your bakery", "مخبزك"))
                .font(.title3.weight(.heavy)).accessibilityAddTraits(.isHeader)
            Text(l("Your shop name, drawings and progress are saved on your device. Your device backups can include them. You can export a copy or erase progress in Settings. You can play solo offline.",
                   "يُحفظ اسم مخبزك ورسوماتك وتقدّمك على الجهاز وقد تشملها نسخ الجهاز الاحتياطية. يمكنك تصدير نسخة أو مسح التقدّم من الإعدادات. يمكنك اللعب بمفردك بلا إنترنت."))
            Text(l("Ads can appear on menus and between solo shifts. Reward videos are optional. Finish one to get the offered bonus. Each bakery bonus is available once per game day. You can double tips once per solo shift.",
                   "قد تظهر الإعلانات في القوائم وبين الورديات الفردية. مشاهدة إعلانات المكافآت اختيارية. أكمل الإعلان لتحصل على المكافأة المعروضة. تتوفّر كل مكافأة للمخبز مرة في اليوم داخل اللعبة، ويمكنك مضاعفة الإكراميات مرة في كل وردية فردية."))
        }
        .font(.body.weight(.medium))
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(item: $link) { target in
            if let url = target.url(l) { AdInformation(url: url).ignoresSafeArea() }
        }
    }

    private enum Destination: Int, Identifiable {
        case report, google
        var id: Int { rawValue }
        func url(_ language: Language) -> URL? {
            let address = self == .report ? "https://support.google.com/ads/troubleshooter/4578507"
                                           : "https://policies.google.com/technologies/partner-sites"
            return URL(string: address + "?hl=" + language.rawValue)
        }
    }
}

/// Created exclusively after a player's explicit tap. Never attaches game
/// data or a response identifier to a link.
struct AdInformation: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
