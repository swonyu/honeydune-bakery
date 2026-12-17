import Foundation

extension Regular {
    var commission: Int { 50 + 25 * id }
    var pattern: CookiePattern { CookiePattern.allCases[id] }
    var wish: Words {
        switch self {
        case .fox: Words("A crescent for the bakery window, just like that first croissant.", "أبغى هلال لدريشة المخبز، مثل أول كرواسون.")
        case .tabby: Words("Draw me a clock that always says it’s time for tea.", "ارسم لي ساعة يكون فيها دايم وقت الكرك.")
        case .rabbit: Words("Could you pipe a daisy to match the one behind my ear?", "ممكن ترسم لي وردة تشبه اللي على أذني؟")
        case .bear: Words("I’d love a curl like a brand new fern.", "ودي بلفّة تشبه ورقة نبتتي قبل ما تتفتّح.")
        case .kitten: Words("A heart, please. I’ll send it with my next postcard.", "أبي قلب، برسله مع بطاقتي الجاية.")
        case .camel: Words("One palm tree for Grandma’s farm, please.", "أبغى نخلة مثل نخل مزرعة جدّتي.")
        case .hedgehog: Words("A little rose that won’t lose its petals in the mail.", "وردة صغيرة ما يتناثر ورقها في البريد.")
        case .duck: Words("I’m ready for a boat with a proper sail!", "حان وقت مركب بشراع حقيقي!")
        case .pup: Words("My friend made it here on time. Can we have a star?", "صديقتي وصلت في الموعد، ممكن نجمة لنا؟")
        }
    }

    var thanks: Words {
        switch self {
        case .fox: Words("I saved the two tips for last this time.", "هالمرّة خلّيت الأطراف لآخر لقمة.")
        case .tabby: Words("It’s never been this easy to get my brother out of bed.", "أول مرة يصحى أخوي من النوم بهالسهولة.")
        case .rabbit: Words("Two daisies now. One for each ear.", "صار عندي وردتين، وردة لكل أذن.")
        case .bear: Words("That’s exactly how it looked on Tuesday morning.", "بالضبط زي ما كانت صباح الثلاثاء.")
        case .kitten: Words("The postman wants one, too.", "حتى ساعي البريد طلب وحدة.")
        case .camel: Words("Grandma put the cookie in her best teacup.", "جدّتي حطّتها في أغلى فنجان عندها.")
        case .hedgehog: Words("I got it all the way home without a single petal falling.", "وصلت البيت وما طاحت منها ولا ورقة.")
        case .duck: Words("We sail at breakfast!", "بنبحر وقت الفطور!")
        case .pup: Words("We split it right down the middle. Almost.", "قسمناها بالنصّ بيننا. تقريبًا.")
        }
    }
}

enum CookiePattern: Int, CaseIterable, Identifiable {
    case crescent, clock, daisy, curl, heart, palm, rose, boat, star
    var id: Int { rawValue }
    var name: Words {
        switch self {
        case .crescent: Words("Crescent", "هلال")
        case .clock: Words("Clock", "ساعة")
        case .daisy: Words("Daisy", "أقحوان")
        case .curl: Words("Curl", "لفّة")
        case .heart: Words("Heart", "قلب")
        case .palm: Words("Palm tree", "نخلة")
        case .rose: Words("Rose", "وردة")
        case .boat: Words("Sailboat", "قارب")
        case .star: Words("Star", "نجمة")
        }
    }

    var lines: [[Crumb]] { Self.paths[rawValue] }
    var dots: [Crumb] { Self.guides[rawValue] }
    private static let paths = allCases.map { $0.makeLines() }
    private static let guides = paths.map { lines in lines.flatMap(sample) }

    // Space guide beads along the actual path length so long straight edges
    // and tightly curved petals count equally when the player traces them.
    private static func sample(_ line: [Crumb]) -> [Crumb] {
        guard let start = line.first else { return [] }
        var result = [start]
        var previous = start
        let spacing = 0.048
        var left = spacing
        for point in line.dropFirst() {
            let length = sqrt(previous.squaredDistance(to: point))
            if length > 0 {
                while left <= length {
                    let t = left / length
                    result.append(Crumb(previous.x + (point.x - previous.x) * t,
                                        previous.y + (point.y - previous.y) * t))
                    left += spacing
                }
                left -= length
            }
            previous = point
        }
        if let end = line.last, end.squaredDistance(to: result.last!) > 0.000625 {
            result.append(end)
        }
        return result
    }

    private func makeLines() -> [[Crumb]] {
        let tau = Double.pi * 2
        func curve(_ n: Int, _ body: (Double) -> Crumb) -> [Crumb] {
            (0...n).map { body(Double($0) / Double(n)).projectedOntoCookie() }
        }
        func circle(_ x: Double, _ y: Double, _ r: Double) -> [Crumb] {
            curve(60) { t in Crumb(x + r * cos(t * tau), y + r * sin(t * tau)) }
        }
        func arc(_ a: Crumb, _ b: Crumb, _ c: Crumb) -> [Crumb] {
            curve(20) { t in
                let p = (1 - t) * (1 - t), q = 2 * t * (1 - t), s = t * t
                return Crumb(p * a.x + q * b.x + s * c.x, p * a.y + q * b.y + s * c.y)
            }
        }
        switch self {
        case .crescent:
            let outer = curve(64) { t in
                let angle = -1.31 - t * 3.84
                return Crumb(0.53 + 0.297 * cos(angle), 0.49 + 0.297 * sin(angle))
            }
            let inner = arc(outer[64], Crumb(0.26, 0.54), outer[0])
            return [outer + inner.dropFirst()]
        case .clock:
            return [circle(0.5, 0.5, 0.299), [Crumb(0.5, 0.313), Crumb(0.5, 0.5), Crumb(0.643, 0.562)]]
        case .daisy:
            let petals = curve(150) { t in
                let angle = t * tau
                let r = 0.213 - 0.094 * cos(5 * (angle + .pi / 2) + .pi)
                return Crumb(0.5 + r * cos(angle), 0.515 + r * sin(angle))
            }
            return [petals, circle(0.5, 0.515, 0.055)]
        case .curl:
            return [curve(110) { t in
                let radius = 0.026 + 0.3 * t
                return Crumb(0.493 + radius * cos(1.9 * tau * t), 0.536 + radius * sin(1.9 * tau * t))
            }]
        case .heart:
            return [curve(100) { t in
                let a = t * tau, s = sin(a)
                let y = 13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)
                return Crumb(0.5 + 0.304 * s * s * s, 0.465 - y * 0.019)
            }]
        case .palm:
            let stem = Crumb(0.5, 0.4)
            return [arc(stem, Crumb(0.55, 0.585), Crumb(0.45, 0.813)),
                    arc(Crumb(0.355, 0.81), Crumb(0.44, 0.79), Crumb(0.585, 0.803)),
                    arc(stem, Crumb(0.34, 0.32), Crumb(0.19, 0.534)),
                    arc(stem, Crumb(0.355, 0.13), Crumb(0.267, 0.276)),
                    arc(stem, Crumb(0.68, 0.31), Crumb(0.81, 0.54)),
                    arc(stem, Crumb(0.645, 0.139), Crumb(0.736, 0.28))]
        case .rose:
            return [curve(92) { t in
                let radius = 0.022 + 0.185 * t, angle = t * tau * 1.65
                return Crumb(0.49 + radius * cos(angle), 0.361 + radius * sin(angle))
            },
            arc(Crumb(0.49, 0.50), Crumb(0.55, 0.69), Crumb(0.445, 0.81)),
            arc(Crumb(0.51, 0.68), Crumb(0.64, 0.65), Crumb(0.717, 0.528)) +
            arc(Crumb(0.717, 0.528), Crumb(0.55, 0.52), Crumb(0.51, 0.68)).dropFirst()]
        case .boat:
            return [[Crumb(0.188, 0.602), Crumb(0.81, 0.602), Crumb(0.689, 0.744),
                     Crumb(0.31, 0.744), Crumb(0.188, 0.602)],
                    [Crumb(0.46, 0.598), Crumb(0.46, 0.167), Crumb(0.696, 0.518), Crumb(0.461, 0.518)]]
        case .star:
            return [(0...10).map { i in
                let r = i.isMultiple(of: 2) ? 0.337 : 0.156
                let a = -Double.pi / 2 + Double(i) * tau / 10
                return Crumb(0.5 + r * cos(a), 0.522 + r * sin(a))
            }]
        }
    }
}

