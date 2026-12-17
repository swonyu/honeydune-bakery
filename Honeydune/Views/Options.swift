import SwiftUI

struct OptionsPage: View {
    @Bindable var desk: Counter
    @State private var confirm = false
    var body: some View {
        let l = desk.l
        if desk.area == .bakery {
            WarmButton(title: l("Main menu", "القائمة الرئيسية"), art: "toque", shade: .honey) {
                desk.go(.marina)
            }.accessibilityIdentifier("home")
            VStack(alignment: .leading, spacing: 12) {
            Text(l("Language", "اللغة")).font(.headline)
            SegmentBar(titles: ["English", "العربية"], selected: Binding(
                get: { desk.l == .en ? 0 : 1 },
                set: { desk.prefs.language = $0 == 0 ? .en : .ar }))
            }
        }
        VStack(spacing: 5) {
            setting("music.note", l("Music", "الموسيقى"), $desk.prefs.music)
            setting("speaker.wave.2.fill", l("Sound effects", "المؤثرات الصوتية"), $desk.prefs.effects)
            setting("iphone.radiowaves.left.and.right", l("Haptics", "الاهتزازات"), $desk.prefs.haptics)
            setting("leaf.fill", l("Reduce motion", "تقليل الحركة"), $desk.prefs.gentleMotion)
            if desk.area == .bakery {
                setting("textformat.size.larger", l("Large controls", "عناصر تحكّم كبيرة"),
                        Binding(get: { desk.prefs.largeControls == true }, set: { desk.prefs.largeControls = $0 }))
                    .accessibilityIdentifier("large.controls")
                setting("timer", l("Relaxed timing", "توقيت مريح"),
                        Binding(get: { desk.relaxed }, set: { desk.prefs.relaxedTiming = $0 }))
                    .accessibilityIdentifier("relaxed.timing")
                    .disabled(UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning)
                Text(l("With relaxed timing, tap again any time during prep for the bonus. This is on automatically with VoiceOver or Switch Control.",
                       "مع التوقيت المريح، اضغط مرة أخرى أثناء التحضير للمكافأة. تعمل الميزة تلقائيًا مع قارئ الشاشة أو التحكم بالتبديل."))
                    .font(.footnote).fixedSize(horizontal: false, vertical: true)
            } else {
                setting("hand.tap.fill", "Kitchen guide",
                        Binding(get: {desk.prefs.kitchenGuides != false},set: {desk.prefs.kitchenGuides=$0}))
                    .accessibilityIdentifier("settings.guide")
                setting("arrow.left.arrow.right", "Left-handed buttons",
                        Binding(get: {desk.prefs.leftHanded == true},set: {desk.prefs.leftHanded=$0}))
                    .accessibilityIdentifier("settings.left")
                Text("Tap a station to move and cook. You can queue four stops for each chef. Swap chefs while the oven runs.")
                    .font(.subheadline).fixedSize(horizontal:false,vertical:true)
            }
        }
        .tint(.mintLeaf)
        Divider()
        if desk.area == .bakery {
            WarmButton(title: l("How to play", "طريقة اللعب"), art: "toque", shade: .butter) { desk.open(.help) }
                .accessibilityIdentifier("how")
        }
        WarmButton(title: l("Back up or restore", "نسخ احتياطي واستعادة"), art: "journal", shade: .butter) {
            desk.open(.backups)
        }.accessibilityIdentifier("backups")
        WarmButton(title: desk.adFree ? l("Ad-free", "بدون إعلانات") : l("Remove Ads", "إزالة الإعلانات"), art: "crown", shade: .honey) {
            desk.open(.noAds)
        }.accessibilityIdentifier("store.fromSettings")
        WarmButton(title: l("Ad privacy & reporting", "خصوصية الإعلانات والإبلاغ عنها"), shade: .butter) {
            desk.open(.advertising)
        }.accessibilityIdentifier("ad.privacy")
        WarmButton(title: l("Privacy policy","سياسة الخصوصية"), shade: .butter) {
            desk.open(.privacy)
        }.accessibilityIdentifier("policy.open")
        VStack(spacing: 8) {
            Text(l("Kitchen scores and your bakery are saved on this device. Deleting the game removes both.", "يُحفظ تقدمك على هذا الجهاز. حذف اللعبة يحذف مخبزك المحفوظ محليًا."))
                .font(.subheadline).multilineTextAlignment(.center)
            Button(l("Reset game", "إعادة ضبط اللعبة"), role: .destructive) { confirm = true }
                .foregroundStyle(Color.cherry).frame(minHeight: 44)
                .accessibilityIdentifier("reset")
                .alert(l("Erase all progress?", "هل تريد حذف كل التقدّم؟"), isPresented: $confirm) {
                    Button(l("Erase progress", "حذف التقدّم"), role: .destructive) { desk.reset() }
                    Button(l("Keep playing", "متابعة اللعب"), role: .cancel) {}
                } message: {
                    Text(l("This erases kitchen scores, bakery progress and the previous save. Copies you saved in Files are kept.", "سيُحذف الحفظ الحالي والمخبز السابق. النسخ التي حفظتها في الملفات ستبقى."))
                }
        }
        Text("Honeydune Rush · 1.0").font(.footnote.weight(.semibold)).foregroundStyle(Color.caramel)
    }

    private func setting(_ icon: String, _ title: String, _ binding: Binding<Bool>) -> some View {
        Toggle(isOn: binding) {
            Label(title, systemImage: icon).font(.headline)
        }.frame(minHeight: 49)
    }
}

struct HowToPage: View {
    let desk: Counter
    var body: some View {
        let l = desk.l, b = desk.game
        let remaining = b.dayGoal - b.dayServed
        ItemRow(art: "shop", title: l(b.district.name),
                subtitle: l("Serve \(remaining) more \(remaining == 1 ? "guest" : "guests") to end the day and pick a perk.", "قدّم الطلبات المتبقية وعددها \(l.number(b.dayGoal - b.dayServed)) لإنهاء اليوم واختيار ميزة الغد."))
            .padding(12).enamel(.butter)
        ItemRow(art: "friend0", title: l("Tap a guest", "اضغط على زبون"),
                subtitle: l("Tap a red plus to start the missing treats. A clock means they’re cooking. Tap a green check to serve. Guests always wait.", "اضغط على علامة الجمع الحمراء لتحضير الطلب. الساعة تعني أنه قيد التحضير. عند ظهور الصح الأخضر اضغط للتقديم. الزبائن ينتظرونك."))
        ItemRow(art: "treat0", title: l("Refill a plate", "املأ الطبق"),
                subtitle: l("The number is your stock. Tap the plate to make a batch for free, even before you run out.", "الرقم هو عدد الحصص الجاهزة. اضغط على الطبق لتحضير دفعة مجانًا قبل نفادها."))
        if desk.prefs.largeControls != true {
            ItemRow(art: "plate", title: l("Carry a treat", "قدّم الطلب بنفسك"),
                    subtitle: l("On the regular counter, drag any treat to a matching guest. One drag serves their full order or starts what’s missing.", "على الطاولة العادية، اسحب أي صنف إلى زبون يطلبه. سحبة واحدة تقدّم الطلب كاملًا أو تبدأ تحضير الناقص."))
        }
        ItemRow(art: "star", title: l("Earn a tip", "اكسب مكافأة"),
                subtitle: desk.relaxed ? desk.timingTip : l("Tap while the line crosses the gold star to finish early and get a tip. Miss it? The batch still finishes.", "اضغط عندما يمر المؤشر بالنجمة الذهبية لتجهز الدفعة مبكرًا وتكسب مكافأة. تكتمل الدفعة حتى لو فاتتك."))
        ItemRow(art: "envelope", title: l("Listen for clues", "انتبه للتلميحات"),
                subtitle: l("Some regulars describe a favorite. Guess it, then serve them to collect a letter.", "يصف بعض الزبائن طلبهم المفضّل. خمّنه وقدّمه لتجمع رسالة."))
        ItemRow(art: "biscuit", title: l("Decorate cookies", "زيّن البسكويت"),
                subtitle: l("Draw a shop sign in Cookies. Letters unlock patterns to trace or stamp onto a cookie for that guest.", "صمّم لافتتك في علبة البسكويت. الرسائل تفتح لك رسومات تقدر تتبّعها أو تطبعها بقالب، وبعدها تهدي البسكويتة لصاحب الطلب."))
        ItemRow(art: "parcel", title: l("Pack gift boxes", "جهّز علب الهدايا"),
                subtitle: l("Learn six recipes and serve ten guests to unlock gift orders. Match four clues and send one of each treat. Finish three boxes in one shop for extra income.",
                            "تعلّم ست وصفات واخدم عشرة زبائن لفتح طلبات الهدايا. رتّب العلبة حسب التلميحات وأرسل حصة من كل صنف. أنجز ثلاث علب في الفرع لتحصل على دخل إضافي."))
        ItemRow(art: "map", title: l("Grow your bakery", "وسّع مخبزك"),
                subtitle: l("Learn both locked recipes. Visit the map to open the next shop. Earlier shops earn coins while you play or rest.", "تعلّم الوصفتين المقفلتين. افتح الفرع التالي من الخريطة. تكسب الفروع السابقة عملات أثناء اللعب أو الراحة."))
        ItemRow(art: "outdoor0", title: l("Make it yours", "زيّن مخبزك"),
                subtitle: l("Tap the shop name at the counter to see your storefront. Choose a name, move decorations and earn three stars in each neighborhood.", "اضغط على اسم الفرع لعرض الواجهة. اختر اسمًا، حرّك الزينة واجمع ثلاث نجوم في كل حي."))
        ItemRow(art: "biscuit", title: l("Sell your own cookies", "بِع بسكويت برسمتك"),
                subtitle: l("From Day 2, open Cookies and draw your shop sign. Bake six cookies and choose a price. The little cookie on a ticket means the guest will buy one with that order.", "من اليوم الثاني افتح البسكويت وارسم لافتة مخبزك. اخبز ٦ بسكويتات وحدّد السعر. إذا ظهرت بسكويتتك على الطلب فالزبون بيشتري وحدة معه."))
        if let special = b.special { ItemRow(art: special.art, title: l(special.name), subtitle: l(special.benefit)) }
        ItemRow(art: "coin", title: l("The till", "الصندوق"),
                subtitle: l("Tap the coins at the top to check your last eight receipts and your team’s earnings.",
                            "اضغط على العملات في الأعلى لعرض آخر ثمانية إيصالات ودخل فريقك."))
        ItemRow(art: b.district.specialty.art, title: l("Here in \(l(b.district.name))", "في \(l(b.district.name))"), subtitle: l(b.district.custom))
        WarmButton(title: l("Back to baking", "العودة للمخبز")) { desk.dismissPage() }
    }
}
