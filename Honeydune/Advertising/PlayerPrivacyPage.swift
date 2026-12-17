import SwiftUI

/// Only publisher-owned HTTPS pages are linked from a release config.
/// Do not derive a destination from a pasted invitation or a backup.
struct PublisherLinks: Equatable {
    let privacy: String
    let support: String

    init?(_ setting: Any?) {
        guard let host = setting as? String, (4...253).contains(host.utf8.count) else {return nil}
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        let digits = UInt8(ascii: "0")...UInt8(ascii: "9")
        let letters = UInt8(ascii: "a")...UInt8(ascii: "z")
        guard parts.count >= 2,
              let end = parts.last, end.count >= 2, end.utf8.allSatisfy(letters.contains),
              parts.allSatisfy({ label in
                  (1...63).contains(label.utf8.count) && label.first != "-" && label.last != "-" &&
                  label.utf8.allSatisfy {letters.contains($0) || digits.contains($0) || $0 == UInt8(ascii: "-")}
              }) else {return nil}
        privacy = "https://\(host)/privacy/"
        support = "https://\(host)/support/"
    }
}

/// The full notice is readable offline, including when there is no ad
/// inventory. Provider pages open only if the player follows a link.
struct PlayerPrivacyPage: View {
    let desk: Counter
    @State private var selected: Destination?
    private var l: Language {desk.l}
    private var pages: PublisherLinks? {PublisherLinks(Bundle.main.object(forInfoDictionaryKey: "HoneydunePublicHost"))}

    private struct Destination: Identifiable {
        let id: URL
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text(l("Honeydune Rush · 14 December 2026", "هاني ديون · 14 ديسمبر 2026"))
                .font(.subheadline.bold()).foregroundStyle(Color.caramel)
            Text(l("Solo play works offline. You don’t need a Honeydune account.",
                   "يمكنك اللعب بمفردك بلا إنترنت ولا تحتاج إلى حساب خاص باللعبة."))
                .font(.title3.weight(.heavy)).accessibilityIdentifier("policy.intro")

            if let pages {
                source(l("Privacy policy online", "سياسة الخصوصية على الإنترنت"), pages.privacy)
                    .accessibilityIdentifier("policy.online")
            }
            heading(l("What stays on your device", "ما يُحفظ على الجهاز"))
            Text(l("Your bakery name, cookie drawings, purchases made with coins, scores, preferences and progress are saved on this device. A short list of your in-game actions lets you resume an unfinished solo shift. The game clears that list when you finish or discard the shift.",
                   "يُحفظ اسم المخبز ورسومات البسكويت والمشتريات بالعملات والنتائج والتفضيلات والتقدّم على الجهاز. تُحفظ حركات الوردية الفردية مؤقتًا لتكمل اللعب لاحقًا، وتُحذف عند إنهائها أو تركها دون حفظ."))
            Text(l("Your device backups may include this data. If you save a game file or share a picture, you choose the destination. Game files include your shop name, designs and scores. The current unfinished shift stays on this device.",
                   "قد تشمل نُسخ الجهاز الاحتياطية هذه البيانات. تختار بنفسك مكان حفظ ملفات اللعبة أو مشاركة الصور. تتضمّن ملفات اللعبة اسم المخبز والتصاميم والنتائج. تبقى الوردية غير المكتملة على هذا الجهاز."))

            if TeamLobby.available {online}

            heading(l("Ads and your choices", "الإعلانات وخياراتك"))
            if desk.ads.sample {
                Text(l("This edition uses test ads. Google’s ad and consent services may still connect to the internet.",
                       "تستخدم هذه النسخة إعلانات تجريبية. قد تتصل خدمات الإعلانات والموافقة من Google بالإنترنت."))
            }
            Text(l("The game asks Google AdMob for nonpersonalized ads. Google may process IP addresses, approximate region, device identifiers, ad views and taps, performance and diagnostics to deliver and measure ads, apply your choices and prevent fraud. The game does not ask for tracking or location permission.",
                   "تطلب اللعبة من Google AdMob إعلانات غير مخصّصة. قد تعالج Google عنوان الإنترنت والمنطقة التقريبية ومعرّفات الجهاز والمشاهدات والنقرات والأداء وبيانات التشخيص لعرض الإعلانات وقياسها وتطبيق خياراتك ومنع الاحتيال. لا تطلب اللعبة إذن التتبع أو الموقع."))
            Text(l("You can skip reward offers. To change available consent choices or report a problem with an ad, open Ad privacy & reporting in Settings.",
                   "يمكنك تجاوز عروض المكافآت. لتغيير خيارات الموافقة المتاحة أو الإبلاغ عن إعلان افتح خصوصية الإعلانات والإبلاغ عنها في الإعدادات."))
            WarmButton(title: l("Ad privacy & reporting", "خصوصية الإعلانات والإبلاغ عنها"), shade: .butter) {
                desk.open(.advertising)
            }.accessibilityIdentifier("policy.ads")
            source(l("Google and partner apps","Google والتطبيقات الشريكة"),
                   "https://policies.google.com/technologies/partner-sites")

            heading(l("Remove Ads", "إزالة الإعلانات"))
            if desk.canPreviewPass {
                Text(l("The free preview switch changes a preference on this device. There is no payment.",
                       "يغيّر مفتاح المعاينة المجانية إعدادًا على هذا الجهاز ولا تدفع أي مبلغ."))
            } else {
                Text(l("Apple handles payment. The game uses Apple’s signed transaction information to verify and restore ad removal. Honeydune receives no payment card details. Resetting progress keeps an Apple purchase in your account.",
                       "تتولى Apple الدفع. تستخدم اللعبة بيانات المعاملة الموقّعة من Apple للتحقق من إزالة الإعلانات واستعادتها ولا تتلقّى بيانات البطاقة. تبقى مشتريات Apple في حسابك عند إعادة ضبط التقدّم."))
            }
            source(l("Apple and the App Store","Apple ومتجر التطبيقات"),
                   "https://www.apple.com/legal/privacy/data/en/app-store/")

            heading(l("Deleting your data", "حذف بياناتك"))
            Text(l("Reset game in Settings erases local progress, kitchen scores and the prior bakery kept for undo. Delete any exported files or pictures from the places you saved them. Removing the app deletes its local files. Apple, Google and other services manage their own records under their policies.",
                   "إعادة ضبط اللعبة من الإعدادات تمسح تقدّمك المحلي ونتائج المطبخ والمخبز السابق المحفوظ للتراجع. احذف الملفات والصور التي صدّرتها من المكان الذي حفظتها فيه. حذف التطبيق يزيل ملفاته المحلية. تدير Apple وGoogle والخدمات الأخرى سجلاتها وفق سياساتها."))
            heading(l("Questions", "للاستفسار"))
            #if HONEYDUNE_APP_STORE
            if let pages {
                source(l("Contact support", "التواصل مع الدعم"), pages.support)
                    .accessibilityIdentifier("policy.support")
            }
            Text(l("Contact the developer through App Support on the Honeydune Rush App Store page.",
                   "للتواصل مع المطوّر اختر دعم التطبيق من صفحة اللعبة في متجر التطبيقات."))
            #else
            Text(l("For questions about this private test, contact the person who provided your copy. Keep room invitations and backup files private.",
                   "للاستفسار عن هذه التجربة الخاصة تواصل مع من أعطاك النسخة. حافظ على خصوصية دعوات الغرفة وملفات النسخ الاحتياطي."))
            #endif
        }
        .font(.body.weight(.medium))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(item: $selected) { item in
            AdInformation(url: item.id).ignoresSafeArea()
        }
    }

    @ViewBuilder private var online: some View {
        heading(l("When you play online", "عند اللعب عبر الإنترنت"))
        Text(l("The two games exchange a random session number, kitchen progress, movements, actions, preset signals, timing and checks to keep the score in sync. Your partner can see what you do in the kitchen. The game does not share your bakery name, drawings, files or wallet with the other chef. Your team result is saved locally.",
               "تتبادل اللعبتان رقم جلسة عشوائيًا وتقدّم المطابخ والحركات والإشارات الجاهزة والتوقيت وبيانات مطابقة النتائج. يرى شريكك ما تفعله في المطبخ. لا تُشارك اللعبة اسم مخبزك أو رسوماتك أو ملفاتك أو رصيدك مع الطاهي الآخر. تُحفظ نتيجة الفريق محليًا."))
        if TeamLobby.apple {
            Text(l("Game Center connects players and handles invitations. Apple may process your gaming profile, when you play and who you play with. You can manage Game Center in Settings.",
                   "يربط Game Center اللاعبين ويتولى الدعوات. قد تعالج Apple ملفك في الألعاب وأوقات اللعب ومن تلعب معهم. يمكنك تغيير إعدادات Game Center من إعدادات الجهاز."))
            source(l("Game Center privacy","خصوصية Game Center"),
                   "https://www.apple.com/legal/privacy/data/en/game-center/")
        }
        #if !HONEYDUNE_APP_STORE
        Text(l("Private test rooms use Cloudflare and a host Mac. These services handle the invitation key and game traffic. Cloudflare can see connection details such as your IP address. The room keeps messages in memory while forwarding them. The game leaves the invitation out of your save.",
               "تمر غرف الاختبار الخاصة عبر Cloudflare وجهاز ماك المضيف. تعالج هذه الخدمات مفتاح الدعوة وحركة اللعب. يمكن لـ Cloudflare رؤية بيانات الاتصال مثل عنوان الإنترنت. تبقى الرسائل في ذاكرة الغرفة أثناء نقلها. لا تُحفظ الدعوة في ملف اللعبة."))
        source(l("Cloudflare privacy","خصوصية Cloudflare"), "https://www.cloudflare.com/privacypolicy/")
        #endif
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.title3.weight(.heavy))
            .accessibilityAddTraits(.isHeader).padding(.top, 5)
    }

    private func source(_ text: String, _ address: String) -> some View {
        Button {
            if let url = URL(string: address) {selected = Destination(id: url)}
        } label: {
            Label(text, systemImage: "arrow.up.right.square")
                .foregroundStyle(Color.mintLeaf)
                .font(.headline).multilineTextAlignment(.leading)
                .frame(minHeight: 44).contentShape(.rect)
        }.buttonStyle(Press())
    }
}
