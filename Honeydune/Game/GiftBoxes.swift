import Foundation

struct PackingSlip: Codable, Equatable {
    var shipped = 0
    var lastDay = 0
    var layout: [Treat]?

    func isValid(at location: District, today: Int) -> Bool {
        guard (0...1_000_000_000).contains(shipped), (0...today).contains(lastDay) else { return false }
        guard let layout else { return true }
        return layout.count == 6 && Set(layout) == Set(location.menu)
    }
}

enum BoxRule: Equatable {
    case slot(Int), left(Int), above(Int), across(Int), next(Int), column(Int), opposite(Int)

    func at(_ goal: [Treat]) -> (Treat, Treat?) {
        switch self {
        case .slot(let n): (goal[n], nil)
        case .left(let n), .next(let n): (goal[n], goal[n + 1])
        case .above(let n), .column(let n): (goal[n], goal[n + 3])
        case .across(let n): (goal[n], goal[n + 2])
        case .opposite(let n): (goal[n], goal[5 - n])
        }
    }

    func satisfied(_ layout: [Treat], goal: [Treat]) -> Bool {
        let (first, second) = at(goal)
        guard let x = layout.firstIndex(of: first) else { return false }
        if case .slot(let slot) = self { return x == slot }
        guard let second, let y = layout.firstIndex(of: second) else { return false }
        switch self {
        case .slot: return false
        case .left: return x / 3 == y / 3 && x + 1 == y
        case .above: return x + 3 == y
        case .across: return x % 3 == 0 && x + 2 == y
        case .next: return x / 3 == y / 3 && abs(x - y) == 1
        case .column: return x % 3 == y % 3
        case .opposite: return x % 3 != 1 && x + y == 5
        }
    }

    static let positions = [
        Words("Top left", "أعلى اليسار"), Words("Top middle", "أعلى الوسط"), Words("Top right", "أعلى اليمين"),
        Words("Bottom left", "أسفل اليسار"), Words("Bottom middle", "أسفل الوسط"), Words("Bottom right", "أسفل اليمين")
    ]

    var instruction: Words {
        switch self {
        case .slot(let position): Self.positions[position]
        case .left: Words("just left of", "مباشرةً يسار")
        case .above: Words("directly above", "فوق مباشرةً")
        case .across: Words("two spots left of", "خانتين يسار")
        case .next: Words("beside", "بجانب")
        case .column: Words("in the same column as", "في نفس عمود")
        case .opposite: Words("opposite corner from", "في الزاوية المقابلة لـ")
        }
    }
}

struct BoxOrder: Equatable, Hashable {
    let district: District
    let number: Int
    var chapter: Int { min(number, 3) }
    var regular: Regular {
        if number >= 3 { return Regular.allCases[(number + district.id * 3) % Regular.allCases.count] }
        let hosts: [[Regular]] = [[.fox, .tabby, .camel], [.rabbit, .kitten, .hedgehog],
                                  [.duck, .fox, .bear], [.bear, .pup, .tabby], [.kitten, .camel, .rabbit]]
        return hosts[district.id][number]
    }

    var title: Words {
        let titles = [
            Words("Safi’s first delivery", "أول توصيل لصافي"), Words("Tea at the clock shop", "شاي محل الساعات"), Words("The harvest table", "سفرة الحصاد"),
            Words("A florist’s lunch", "غداء بائعة الورد"), Words("Postcards in the park", "بطاقات الحديقة"), Words("A dozen roses", "باقة الورد"),
            Words("The little regatta", "سباق القوارب"), Words("Off to the lighthouse", "رحلة إلى المنارة"), Words("The tide pool club", "أصدقاء الشاطئ"),
            Words("Sunday on the trail", "نزهة الجبل"), Words("Two forks for two", "شوكتان لصديقين"), Words("Tea above the clouds", "كرك فوق السحاب"),
            Words("A moonlit sketch", "رسمة على ضوء القمر"), Words("Grandma’s lantern", "فانوس جدّتي"), Words("Flowers for the court", "ورود الباحة")
        ]
        if number >= 3 { return Words("The travelling bakery", "المخبز المتجوّل") }
        return titles[district.id * 3 + number]
    }

    var reply: Words {
        let replies = [
            Words("I rang the bell twice. They knew it was me before they opened the door.", "دقّيت الجرس مرتين. عرفوني قبل ما يفتحون الباب."),
            Words("All twelve clocks chimed just as we took the first sip.", "دقّت الساعات الاثنتا عشرة مع أول رشفة كرك."),
            Words("The last bun went to the person who picked the first date.", "آخر خبزة كانت من نصيب اللي قطف أول تمرة."),
            Words("We tucked a sprig of mint into every bouquet after lunch.", "بعد الغداء حطّينا غصن نعناع في كل باقة."),
            Words("I painted the empty box. The crumbs looked like stars.", "رسمت العلبة الفاضية. الفتات كان يشبه النجوم."),
            Words("The box smelled so sweet, the bees followed me all the way to the gate.", "من حلاوة ريحة العلبة لحقني النحل لين البوابة."),
            Words("I won the race! There were only two boats. Both were mine.", "فزت بالسباق! كان فيه قاربين بس، وكلهم لي."),
            Words("We counted six ships, a diving bird and one very hungry lighthouse keeper.", "عدّينا ست سفن وطير يغوص وحارس منارة جوعان مرّة."),
            Words("The anemones opened up when they saw the pistachio roll. I think.", "تفتّحت شقائق البحر يوم شافت رول الفستق. أظن."),
            Words("We stopped every ten steps for the view. And another bite.", "كنّا نوقف كل عشر خطوات عشان المنظر. وعشان لقمة زيادة."),
            Words("This time my friend brought the forks. I brought the box.", "هالمرّة صديقتي جابت الشوك وأنا جبت العلبة."),
            Words("We were so high up that the steam from my cup joined a cloud.", "كنّا فوق لدرجة إن بخار الكرك صار جزء من سحابة."),
            Words("The moon moved halfway across the paper before I got it right.", "قطع القمر نصّ الورقة قبل ما أضبط رسمته."),
            Words("Grandma lit her oldest lantern. She said it was a special occasion.", "جدّتي ولّعت أقدم فانوس عندها. تقول إن اليوم مناسبة خاصة."),
            Words("For once, we took the short way home. We had cake to share.", "هالمرّة رجعنا من الطريق القصير. معنا كيكة نبي نتقاسمها.")
        ]
        if number >= 3 { return Words("There was just enough for everyone on the way home.", "كفّت العلبة كل اللي رجعوا معنا.") }
        return replies[district.id * 3 + number]
    }

    var reward: Int {
        let base = [95, 175, 340, 830, 1_100][district.id]
        return base * [100, 120, 140, 90][chapter] / 100
    }

    var requiredSales: Int {
        let gates = district == .palm ? [10, 18, 26] : [3, 13, 23]
        return gates[min(number, 2)]
    }

    // Each set of four constraints has one solution among all 720 layouts.
    // Rotate the treat assignments for repeat deliveries, keeping the clues truthful.
    private static let patterns: [[BoxRule]] = [
        [.slot(3), .left(0), .left(1), .left(4)],
        [.slot(1), .above(2), .left(0), .left(3)],
        [.above(0), .left(0), .above(2), .slot(4)],
        [.slot(5), .left(3), .left(0), .left(1)],
        [.slot(1), .across(0), .left(3), .across(3)],
        [.left(0), .across(0), .across(3), .slot(4)],
        [.slot(2), .left(0), .column(0), .left(4)],
        [.column(0), .left(1), .above(2), .next(3)],
        [.next(0), .column(1), .above(2), .slot(3)],
        [.across(0), .above(1), .column(2), .next(3)],
        [.left(0), .column(0), .above(2), .next(4)],
        [.across(0), .next(0), .above(1), .across(3)],
        [.above(0), .above(1), .opposite(2), .slot(5)],
        [.opposite(0), .above(1), .above(2), .slot(3)],
        [.across(0), .above(1), .opposite(2), .next(4)]
    ]

    var rules: [BoxRule] {
        let index = number < 3 ? district.id * 3 + number : (number * 7 + district.id * 3) % Self.patterns.count
        return Self.patterns[index]
    }

    var target: [Treat] {
        var menu = district.menu
        if number == 0 && district == .palm { return menu }
        var seed = UInt64(137 * (district.id + 1) + number * 31)
        for i in (1...5).reversed() {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            menu.swapAt(i, Int((seed >> 32) % UInt64(i + 1)))
        }
        return menu
    }

    var initial: [Treat] {
        let goal = target
        let mix: [[Int]] = [
            [3, 1, 2, 0, 4, 5], [1, 0, 2, 5, 4, 3], [2, 4, 0, 3, 5, 1],
            [3, 2, 4, 0, 1, 5], [3, 0, 5, 1, 2, 4], [5, 2, 4, 1, 3, 0]
        ]
        let level = number < 3 ? min(mix.count - 1, district.id + number) : 3 + (number + district.id) % 3
        return mix[level].map { goal[$0] }
    }

    func solved(_ layout: [Treat]) -> Bool { layout == target }

    func suggestedSwap(_ layout: [Treat]) -> (Int, Int)? {
        let goal = target
        guard goal.count == layout.count,
              let from = goal.indices.first(where: { goal[$0] != layout[$0] }),
              let to = layout.firstIndex(of: goal[from]) else { return nil }
        return (from, to)
    }
}

extension Bakery {
    func packingSlip(_ site: District) -> PackingSlip { boxes?[site.id] ?? PackingSlip() }

    func pendingBox(at site: District) -> BoxOrder {
        BoxOrder(district: site, number: packingSlip(site).shipped)
    }

    func canPack(at site: District) -> Bool {
        let slip = packingSlip(site)
        guard !awaitingChoice, site.id < branches, unlocked == 6 else { return false }
        return localServed[site.id] >= pendingBox(at: site).requiredSales && (slip.shipped < 3 || slip.lastDay < day)
    }

    var box: BoxOrder? { canPack(at: district) ? pendingBox(at: district) : nil }
    var boxCount: Int { (boxes ?? [:]).values.reduce(0) { $0 + $1.shipped } }
    var completedRoutes: Int { (boxes ?? [:]).values.filter { $0.shipped >= 3 }.count }

    func arrangement(_ order: BoxOrder) -> [Treat] {
        packingSlip(order.district).layout ?? order.initial
    }

    @discardableResult
    mutating func swap(_ first: Int, _ second: Int, in order: BoxOrder) -> Bool {
        guard order == box, first != second else { return false }
        var items = arrangement(order)
        guard items.indices.contains(first) && items.indices.contains(second) else { return false }
        items.swapAt(first, second)
        var slip = packingSlip(district)
        slip.layout = items
        if boxes == nil { boxes = [:] }
        boxes?[district.id] = slip
        return true
    }

    mutating func ship(_ order: BoxOrder, now: TimeInterval) -> Bool {
        guard order == box, order.solved(arrangement(order)), menu.allSatisfy({ plates[$0.id].stock > 0 }) else { return false }
        settle(now: now)
        for treat in menu {
            plates[treat.id].stock -= 1
            if level(.baker) > 0, plates[treat.id].stock == 0 { start(treat, now: now) }
        }
        if boxes == nil { boxes = [:] }
        boxes?[district.id] = PackingSlip(shipped: order.number + 1, lastDay: day)
        earn(order.reward)
        return true
    }
}

