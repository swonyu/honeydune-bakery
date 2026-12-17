import SwiftUI

@main
struct HoneyduneApp: App {
    @State private var desk: Counter

    init() {
        var file = SaveGame()
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            file = SaveGame(folder: URL.temporaryDirectory.appending(path: "HoneyduneTestHost"))
        }
        if ProcessInfo.processInfo.arguments.contains("-uitest") {
            file = SaveGame(folder: URL.applicationSupportDirectory.appending(path: "Playtest"))
            if ProcessInfo.processInfo.arguments.contains("-fresh") {
                try? FileManager.default.removeItem(at: file.folder)
            }
        }
        #endif
        _desk = State(initialValue: Counter(file: file))
    }

    var body: some Scene {
        WindowGroup {
            GameRoot(desk: desk)
                .frame(minWidth:320,minHeight:548)
        }
        .windowResizability(.contentMinSize)
    }
}

struct GameRoot: View {
    @Bindable var desk: Counter
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let l = desk.l
        let quiet = reduceMotion || desk.prefs.gentleMotion
        let deadline = desk.nextDeadline
        ZStack {
            Color.butter.ignoresSafeArea()
            // Storage recovery may outlive a frame or an entire background
            // interval. Keep the same paused shift until retry or replacement.
            if desk.area == .kitchen {
                KitchenGame(desk: desk)
                    .accessibilityHidden(desk.diskStatus != .clean)
                    .allowsHitTesting(desk.diskStatus == .clean)
            }
            if desk.diskStatus != .clean {
                RecoveryNotice(desk: desk)
            } else if desk.area == .marina {
                RushRoot(desk: desk)
            } else if desk.area == .bakery {
                if type >= .xxxLarge || desk.prefs.largeControls == true {
                    ExpandedCounter(desk: desk)
                } else {
                    BakeryView(desk: desk)
                        // The keyboard in the name sheet must not resize the counter.
                        .ignoresSafeArea(.keyboard, edges: .bottom)
                }
            }
        }
        .sheet(item: $desk.page, onDismiss: { desk.resumeSheets() }) { page in
            GamePage(desk: desk, page: page)
                .disabled(desk.diskStatus != .clean && page != .backups)
                .id(l)
                .environment(\.layoutDirection, l == .en ? .leftToRight : .rightToLeft)
                .environment(\.locale, l.locale)
                .environment(\.quietGame, quiet)
                .presentationBackground(Color.vanilla)
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(30)
                .presentationDetents([.large])
        }
        .environment(\.layoutDirection, l == .en ? .leftToRight : .rightToLeft)
        .environment(\.locale, l.locale)
        .environment(\.quietGame, quiet)
        .fontDesign(.rounded)
        .preferredColorScheme(.light)
        .statusBarHidden(true)
        .onChange(of: phase, initial: true) { _, newValue in
            desk.setActive(newValue == .active)
        }
        .task { desk.lobby.bootstrap() }
        .task { await desk.pass.start() }
        .task(id: phase) {
            if phase == .active { await desk.pass.refreshEntitlements() }
        }
        .onChange(of: AdSession(active: phase == .active && desk.diskStatus == .clean,
                                allowed: desk.adPermission, baking: desk.area == .bakery), initial: true) { _, session in
            desk.ads.setActive(session.active, served: desk.game.served, permitted: session.allowed, baking: session.baking)
        }
        .onChange(of: desk.ads.takingOver) { desk.syncSound() }
        .onChange(of: desk.page) { desk.ads.refresh() }
        .onChange(of: desk.prefs) { _, _ in
            desk.clearTip()
            desk.syncSound()
            desk.save()
        }
        .task(id: deadline) { await desk.awaitDeadline(deadline) }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            desk.tick(clockChanged: true)
        }
    }
}

private struct AdSession: Equatable {
    let active: Bool
    let allowed: Bool
    let baking: Bool
}

private struct RecoveryNotice: View {
    let desk: Counter
    @State private var confirming = false
    @Environment(\.dynamicTypeSize) private var type
    private var l: Language { desk.l }

    private var title: String {
        switch desk.diskStatus {
        case .recovered: l("Bakery recovered", "استعدنا المخبز")
        case .damaged: l("Find your bakery", "استرجع مخبزك")
        case .newerVersion: l("A newer version is needed", "تحتاج إصدارًا أحدث")
        case .cannotRead: l("Your save is unavailable", "يتعذر فتح الحفظ الآن")
        case .unavailable: l("Progress isn’t saving", "يتعذر حفظ التقدم")
        case .clean: ""
        }
    }

    private var detail: String {
        switch desk.diskStatus {
        case .recovered:
            l("We restored the last readable save. A few recent changes may be missing.",
              "استعدنا آخر نسخة سليمة. قد تفقد بعض التغييرات الأخيرة.")
        case .damaged:
            l("We couldn’t open either save. Your files are untouched. You can open a copy from Files or start again.",
              "تعذّر فتح النسختين المحفوظتين. لم نغيّر ملفاتك. تقدر تفتح نسخة من تطبيق الملفات أو تبدأ من جديد.")
        case .newerVersion:
            l("This bakery was saved with a newer version of Honeydune. Open the newer version to keep playing. Your files are untouched.",
              "حُفظ المخبز بإصدار أحدث من هاني ديون. افتح الإصدار الأحدث لمواصلة اللعب. لم نغيّر ملفاتك.")
        case .cannotRead:
            l("Unlock your device and try again. Your save files haven’t been changed.",
              "افتح قفل الجهاز وحاول مرة ثانية. لم نغيّر ملفات الحفظ.")
        case .unavailable where desk.unsavedKitchen:
            l("Your tips are in memory. Keep the game open, free some space and try again to save the shift.",
              "المكافأة بالذاكرة. أبقِ اللعبة مفتوحة، ووفّر مساحة ثم حاول حفظ الوردية من جديد.")
        case .unavailable where desk.pendingBonus != nil:
            l("You earned the ad reward. Keep the game open until you can save it. Free some space and try again, or save a backup below.",
              "حصلت على مكافأة الإعلان. أبقِ اللعبة مفتوحة حتى تتمكن من حفظها. أفرغ بعض المساحة وحاول مجددًا أو احفظ نسخة احتياطية أدناه.")
        case .unavailable:
            l("Check free space on your device and try again. You can also save a copy to Files.",
              "تأكد من مساحة التخزين في الجهاز وحاول مجددًا. تقدر تحفظ نسخة في تطبيق الملفات.")
        case .clean: ""
        }
    }

    var body: some View {
        GeometryReader { frame in
            ScrollView {
                VStack(spacing: 18) {
                    if !type.isAccessibilitySize {
                        Painting(desk.diskStatus == .recovered ? "shop" : "journal", min(146, frame.size.height * 0.20))
                            .accessibilityHidden(true)
                    }
                    Text(title).font(.title.weight(.black)).accessibilityAddTraits(.isHeader)
                    Text(detail).font(.body.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    if desk.diskStatus == .recovered {
                        Text(l("Day \(desk.game.day) · \(l(desk.game.district.name))",
                               "اليوم \(l.number(desk.game.day)) · \(l(desk.game.district.name))"))
                            .font(.headline)
                    }
                    actions
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.cocoa)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: frame.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color.vanilla.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .alert(l("Replace saved games?", "هل تريد استبدال نسخ اللعبة المحفوظة؟"), isPresented: $confirming) {
            Button(l("Replace", "استبدال"), role: .destructive) { desk.reset() }
            Button(l("Cancel", "إلغاء"), role: .cancel) {}
        } message: {
            Text(l("Starting fresh erases both saved games and the previous bakery. Files you exported are kept.",
                   "بدء لعبة جديدة يمسح نسختي اللعب والمخبز السابق. تبقى النسخ التي صدّرتها في الملفات."))
        }
    }

    @ViewBuilder private var actions: some View {
        if desk.diskStatus == .damaged {
            WarmButton(title: l("Open a backup", "افتح نسخة احتياطية")) { desk.open(.backups) }
                .accessibilityIdentifier("recover.open")
            WarmButton(title: l("Start fresh", "البدء من جديد"), shade: .butter) { confirming = true }
                .accessibilityIdentifier("recover.fresh")
        } else {
            WarmButton(title: desk.diskStatus == .recovered ? l("Continue", "متابعة") : l("Try again", "إعادة المحاولة")) {
                desk.retryStorage()
            }.accessibilityIdentifier("recover.retry")
            if desk.diskStatus == .unavailable {
                WarmButton(title: l("Back up or restore", "نسخ احتياطي واستعادة"), shade: .butter) { desk.open(.backups) }
                    .accessibilityIdentifier("recover.open")
            }
        }
    }
}
