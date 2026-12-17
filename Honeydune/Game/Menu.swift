import Foundation

enum Language: String, Codable, CaseIterable {
    case en, ar

    var locale: Locale { Locale(identifier: self == .ar ? "ar_SA" : "en_US") }
    func callAsFunction(_ english: String, _ arabic: String) -> String {
        self == .en ? english : arabic
    }
    func callAsFunction(_ words: Words) -> String { self(words.english, words.arabic) }
    func number(_ value: Int) -> String {
        value.formatted(.number.locale(locale))
    }

    /// The wallet opens the exact ledger. Avoid rounding up to a price
    /// a player cannot afford when the counter needs a short balance.
    func tillBalance(_ value: Int) -> String {
        guard value >= 1_000_000 else { return number(value) }
        return value.formatted(.number.notation(.compactName)
            .precision(.significantDigits(1...3)).rounded(rule: .down).locale(locale))
    }
}

struct Words: Sendable {
    let english: String
    let arabic: String
    init(_ en: String, _ ar: String) { english = en; arabic = ar }
}

enum Treat: Int, CaseIterable, Codable, Identifiable {
    case croissant, milk, roll, karak, tart, bun, macaron, lemonade, fudge, cake

    var id: Int { rawValue }
    var art: String { "treat\(id)" }
    var name: Words {
        switch self {
        case .croissant: Words("Croissant", "كرواسون")
        case .milk: Words("Berry milk", "حليب الفراولة")
        case .roll: Words("Pistachio roll", "رول الفستق")
        case .karak: Words("Karak", "كرك")
        case .tart: Words("Fruit tart", "تارت الفواكه")
        case .bun: Words("Date bun", "خبزة التمر")
        case .macaron: Words("Rose macaron", "ماكرون الورد")
        case .lemonade: Words("Lemon fizz", "ليمون بالنعناع")
        case .fudge: Words("Carob fudge", "كيكة الخروب")
        case .cake: Words("Star cake", "كيكة النجمة")
        }
    }
    var drink: Bool { self == .milk || self == .karak || self == .lemonade }
    var price: Int { [8, 10, 12, 14, 18, 23, 31, 42, 56, 72][id] }
    var seconds: Double { [3.2, 3, 4, 3.6, 4.6, 5, 4.7, 4.4, 5.2, 5.5][id] }
    var cost: Int { self == .tart ? 55 : self == .bun ? 120 : 0 }
}

enum District: Int, CaseIterable, Codable, Identifiable {
    case palm, rose, pier, mountain, palace

    var id: Int { rawValue }
    var art: String { ["palm", "rose", "pier", "mountain", "palace"][id] }
    var name: Words {
        switch self {
        case .palm: Words("Palm Square", "ساحة النخيل")
        case .rose: Words("Rose Market", "سوق الورد")
        case .pier: Words("Pearl Pier", "مرسى اللؤلؤ")
        case .mountain: Words("Cloud Terrace", "شرفة السحاب")
        case .palace: Words("Lantern Court", "باحة الفوانيس")
        }
    }
    var specialty: Treat { [.bun, .macaron, .lemonade, .fudge, .cake][id] }
    var price: Int { [0, 380, 1_250, 3_200, 7_500][id] }
    var visits: Int { [0, 18, 30, 40, 48][id] }
    var rate: Int { [1, 2, 3, 5, 8][id] }
    var menu: [Treat] { [.croissant, .karak, .milk, .roll, .tart, specialty] }
    var custom: Words {
        switch self {
        case .palm: Words("A warm date bun earns 5 extra coins.", "كل خبزة تمر تكسبك ٥ عملات إضافية.")
        case .rose: Words("Serve a pair for 12 extra coins.", "كل طلب من صنفين يكسبك ١٢ عملة إضافية.")
        case .pier: Words("Drinks come in bigger batches.", "تجهّز مشروبًا إضافيًا مع كل دفعة.")
        case .mountain: Words("Double the bonus for perfect timing.", "مكافأة مضاعفة عند التوقيت المثالي.")
        case .palace: Words("Three treats on a ticket earn 60 extra coins.", "كل طلب من ثلاثة أصناف يكسبك ٦٠ عملة إضافية.")
        }
    }
}

enum Upgrade: Int, CaseIterable, Codable, Identifiable {
    case oven, trays, apron, baker, runner, lanterns, cloth, garland

    var id: Int { rawValue }
    var costs: [Int] {
        switch self {
        case .oven: [65, 250, 850, 2_500]
        case .trays: [100, 410, 1_450]
        case .apron: [75, 350, 1_100, 3_600]
        case .baker: [220]
        case .runner: [380, 1_050, 2_800]
        case .lanterns: [145]
        case .cloth: [235]
        case .garland: [375]
        }
    }
    var art: String {
        switch self {
        case .oven: "oven"
        case .trays: "plate"
        case .apron: "toque"
        case .baker: "baker"
        case .runner: "runner"
        case .lanterns: "lanterns"
        case .cloth: "cloth"
        case .garland: "garland"
        }
    }
    var name: Words {
        switch self {
        case .oven: Words("Kitchen tools", "أدوات المطبخ")
        case .trays: Words("Bigger trays", "صوانٍ أكبر")
        case .apron: Words("Fancy wrapping", "تغليف الهدايا")
        case .baker: Words("Miso the baker", "الخباز ميسو")
        case .runner: Words("Pip the courier", "المندوب بيب")
        case .lanterns: Words("Firefly lights", "أنوار اليراعات")
        case .cloth: Words("Picnic cloth", "مفرش النزهة")
        case .garland: Words("Flower garland", "عقد الورد")
        }
    }
    var benefit: Words {
        switch self {
        case .oven: Words("Cut prep time by 12% of the original time per level.", "يقل وقت التحضير بنسبة ١٢٪ من الوقت الأصلي لكل مستوى.")
        case .trays: Words("One extra serving per batch and room for two more on each plate.", "حصّة إضافية في كل دفعة ومكان لحصّتين إضافيتين في كل طبق.")
        case .apron: Words("Each level unlocks a new bag and adds 3 coins to every order.", "كل مستوى يفتح كيسًا جديدًا ويضيف ٣ عملات لكل طلب.")
        case .baker: Words("Starts a fresh batch whenever a plate runs out.", "يبدأ بتحضير دفعة جديدة كلما فرغ طبق.")
        case .runner: Words("Delivers orders off-screen for 4 coins a minute per level, even while away.", "يوصل طلبات خارجية ويكسبك ٤ عملات في الدقيقة لكل مستوى حتى في غيابك.")
        case .lanterns: Words("A string of warm lights across your stall.", "سلسلة أضواء دافئة فوق المخبز.")
        case .cloth: Words("A soft gingham cloth under the plates.", "مفرش مربّع النقشة تحت الأطباق.")
        case .garland: Words("Fresh blooms from the rose growers.", "ورود طازجة من مزارع الورد.")
        }
    }
    var decor: Bool { id >= Upgrade.lanterns.id }
}

enum Special: Int, Codable, CaseIterable, Identifiable {
    case tips, generous, quick
    var id: Int { rawValue }
    var art: String { ["coin", "treat0", "oven"][id] }
    var name: Words {
        switch self {
        case .tips: Words("Tip jar", "حصّالة")
        case .generous: Words("Baker’s dozen", "دفعة أكبر")
        case .quick: Words("Hot ovens", "أفران ساخنة")
        }
    }
    var benefit: Words {
        switch self {
        case .tips: Words("+5 coins per order", "٥ عملات إضافية لكل طلب")
        case .generous: Words("+1 serving per batch", "حصّة إضافية لكل دفعة")
        case .quick: Words("25% less prep time", "وقت تحضير أقل بـ ٢٥٪")
        }
    }
}
