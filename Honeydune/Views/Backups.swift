import SwiftUI
import UniformTypeIdentifiers

struct BakeryDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(_ game: Bakery) throws {
        data = try BakeryBackup(game).encode()
    }

    init(configuration: ReadConfiguration) throws {
        guard let content = configuration.file.regularFileContents else { throw BakeryBackup.Failure.invalid }
        _ = try BakeryBackup.decode(content)
        data = content
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct BackupPage: View {
    let desk: Counter
    @State private var document: BakeryDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var reading: URL?
    @State private var previous: BakeryBackup?
    @State private var candidate: BakeryBackup?
    @State private var note: String?
    @State private var failure: String?
    @State private var confirm = false
    private var l: Language { desk.l }

    var body: some View {
        VStack(spacing: 19) {
            if let candidate {
                let game = candidate.bakery
                Text(l("Check your backup", "راجع النسخة الاحتياطية")).font(.title2.weight(.black))
                    .accessibilityAddTraits(.isHeader)
                FrontScene(photo: FrontPhoto(game: game, site: game.district, l: l)).frame(maxWidth: 248)
                summary(game)
                Text(desk.diskStatus == .damaged ?
                       l("This copy will replace both unreadable saves.", "ستحل هذه النسخة محل النسختين التالفتين.") :
                       l("Restoring replaces your current bakery. Your language and sound settings stay the same.",
                       "استعادة النسخة تستبدل مخبزك الحالي. لن تتغيّر إعدادات اللغة والصوت."))
                    .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
                if desk.savedShift != nil {
                    Text(shiftWarning).font(.subheadline.weight(.heavy))
                        .foregroundStyle(Color.cherry).multilineTextAlignment(.center)
                }
                WarmButton(title: l("Restore this bakery", "استعد هذا المخبز")) { confirm = true }
                    .accessibilityIdentifier("backup.restore")
                WarmButton(title: desk.diskStatus == .damaged ? l("Back", "رجوع") :
                           l("Keep my current bakery", "احتفظ بمخبزي الحالي"), shade: .butter) {
                    self.candidate = nil
                    failure = nil
                }.accessibilityIdentifier("backup.cancel")
            } else if reading != nil {
                ProgressView(l("Opening backup…", "نفتح النسخة الاحتياطية…")).tint(.mintLeaf)
            } else {
                actions
            }
            if let failure {
                Text(failure).font(.body.weight(.bold)).foregroundStyle(Color.cherry)
                    .accessibilityIdentifier("backup.error").multilineTextAlignment(.center)
            }
            if let note {
                Text(note).font(.body.weight(.bold)).foregroundStyle(Color.mintLeaf)
                    .accessibilityIdentifier("backup.status").multilineTextAlignment(.center)
            }
        }
        .onAppear { previous = desk.previousBakery() }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: "Honeydune-Day-\(desk.game.day)") { result in
            document = nil
            switch result {
            case .success: note = l("Saved a copy in Files.", "حُفظت نسخة في الملفات.")
            case .failure(let error):
                if !isCancelled(error) {
                    failure = l("Couldn’t save a copy. Choose a different folder or check free space.",
                                "تعذّر حفظ النسخة. اختر مجلدًا آخر أو تأكد من المساحة المتاحة.")
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): reading = url
            case .failure(let error): if !isCancelled(error) { failure = readError(error) }
            }
        }
        .task(id: reading) {
            guard let url = reading else { return }
            do {
                let backup = try await Task.detached(priority: .userInitiated) {
                    let granted = url.startAccessingSecurityScopedResource()
                    defer { if granted { url.stopAccessingSecurityScopedResource() } }
                    return try BakeryBackup.read(from: url)
                }.value
                if !Task.isCancelled { candidate = backup }
            } catch {
                if !Task.isCancelled && !isCancelled(error) { failure = readError(error) }
            }
            if !Task.isCancelled { reading = nil }
        }
        .alert(l("Replace your bakery?", "استبدال المخبز؟"), isPresented: $confirm) {
            Button(l("Replace bakery", "استبدال المخبز"), role: .destructive) {
                guard let candidate else { return }
                do { try desk.restore(candidate) }
                catch {
                    failure = l("Couldn’t restore. Your current bakery is still here. Check free space and try again.",
                                "تعذّرت الاستعادة. مخبزك الحالي محفوظ. تأكد من المساحة وحاول مجددًا.")
                }
            }
            Button(l("Cancel", "إلغاء"), role: .cancel) {}
        } message: {
            if desk.diskStatus == .damaged {
                Text(l("This will replace both unreadable saves.", "سيستبدل هذا النسختين التالفتين."))
            } else {
                let previousNote=l("You can recover your current bakery from Previous bakery until your next restore or reset.",
                                   "ستجد مخبزك الحالي في المخبز السابق إلى أن تستعيد نسخة أخرى أو تعيد ضبط اللعبة.")
                Text(desk.savedShift == nil ? previousNote : previousNote+" "+shiftWarning)
            }
        }
    }

    private var shiftWarning: String {
        l("Restoring permanently discards your unfinished solo shift.",
          "ستحذف الاستعادة جولتك الفردية غير المكتملة نهائيًا.")
    }

    @ViewBuilder private var actions: some View {
        if desk.diskStatus != .damaged {
            Sign(book: desk.game.album, size: 83)
            summary(desk.game)
            Text(l("Keep a copy in Files before switching devices or deleting the game. Finish your solo shift first. Unfinished shifts stay on this device.",
                   "احتفظ بنسخة في الملفات قبل تغيير جهازك أو حذف اللعبة. أكمل جولتك الفردية أولًا فالجولات غير المكتملة تبقى على هذا الجهاز فقط."))
                .multilineTextAlignment(.center)
            WarmButton(title: l("Save a copy to Files", "احفظ نسخة في الملفات"), art: "journal") {
                failure = nil
                note = nil
                do {
                    document = try BakeryDocument(desk.game)
                    exporting = true
                } catch { failure = l("Couldn’t make a copy of this save.", "تعذّر إنشاء نسخة من هذا الحفظ.") }
            }.accessibilityIdentifier("backup.export")
        }
        WarmButton(title: l("Open a backup", "افتح نسخة احتياطية"), shade: .butter) {
            failure = nil
            note = nil
            importing = true
        }.accessibilityIdentifier("backup.open")
        Text(l("Backups include your shop name, cookie drawings, orders, tips and scores. Only restore a Honeydune file you trust.",
               "تشمل النسخة اسم المخبز ورسوماتك وطلباتك وتقدّمك. استخدم ملفًا للعبة من مصدر تثق به."))
            .font(.subheadline).multilineTextAlignment(.center)
        if let previous {
            Perforation()
            Text(l("Previous bakery", "المخبز السابق")).font(.headline.weight(.heavy))
            summary(previous.bakery)
            WarmButton(title: l("Review previous bakery", "اعرض المخبز السابق"), shade: .butter) {
                failure = nil
                note = nil
                candidate = previous
            }.accessibilityIdentifier("backup.previous")
        }
    }

    private func summary(_ game: Bakery) -> some View {
        VStack(spacing: 7) {
            Text(verbatim: game.bakeryName(l)).font(.title3.weight(.black))
            Text(l("Day \(l.number(game.day)) · \(game.branches)/5 shops · \(l.number(game.served)) \(game.served == 1 ? "order" : "orders")",
                   "اليوم \(l.number(game.day)) · المخابز \(l.number(game.branches))/٥ · الطلبات \(l.number(game.served))"))
                .font(.subheadline.weight(.semibold))
            CoinLabel(value: game.coins, language: l, size: 20)
        }.multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16).padding(.horizontal, 9)
            .background(Color.white.opacity(0.85), in: .rect(cornerRadius: 17))
            .accessibilityElement(children: .combine)
    }

    private func isCancelled(_ error: Error) -> Bool {
        let issue = error as NSError
        return issue.domain == NSCocoaErrorDomain && issue.code == NSUserCancelledError
    }

    private func readError(_ error: Error) -> String {
        switch error {
        case BakeryBackup.Failure.newerVersion:
            return l("This copy needs a newer version of Honeydune.", "تحتاج هذه النسخة إلى إصدار أحدث من اللعبة.")
        case BakeryBackup.Failure.tooLarge:
            return l("This file is too large to be a Honeydune save.", "حجم الملف أكبر من حجم نسخ اللعبة.")
        default:
            return l("That file couldn’t be opened as a Honeydune backup. Your current save hasn’t changed.",
                     "تعذّر فتح الملف كنسخة احتياطية للعبة. لم يتغيّر حفظك الحالي.")
        }
    }
}

