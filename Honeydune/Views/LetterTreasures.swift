import SwiftUI

/// The little things that made their way into each envelope. The strokes are
/// drawn at the size of the paper, so even very small journal prints stay sharp.
struct LetterTreasure: View {
    let friend: Regular
    var body: some View {
        Canvas { context, size in
            let k = min(size.width / 160, size.height / 120)
            context.translateBy(x: (size.width - 160 * k) / 2, y: (size.height - 120 * k) / 2)
            context.scaleBy(x: k, y: k)
            let pen = Souvenir(context)
            switch friend {
            case .fox: pen.bell()
            case .tabby: pen.fiveMinutes()
            case .rabbit: pen.longWay()
            case .bear: pen.fern()
            case .kitten: pen.blueberrySky()
            case .camel: pen.harvest()
            case .hedgehog: pen.pressedRose()
            case .duck: pen.lemonPeel()
            case .pup: pen.twoForks()
            }
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct Souvenir {
    let canvas: GraphicsContext
    init(_ canvas: GraphicsContext) { self.canvas = canvas }

    typealias Dot = (Double, Double)
    let sienna = Color(red: 0.47, green: 0.225, blue: 0.11)
    let ink = Color(red: 0.34, green: 0.166, blue: 0.10)
    let milk = Color(red: 1.0, green: 0.992, blue: 0.88)
    let straw = Color(red: 1.0, green: 0.87, blue: 0.46)
    let apricot = Color(red: 0.98, green: 0.53, blue: 0.185)
    let pink = Color(red: 1.0, green: 0.565, blue: 0.54)
    let coral = Color(red: 0.905, green: 0.277, blue: 0.26)
    let wine = Color(red: 0.581, green: 0.144, blue: 0.175)
    let pear = Color(red: 0.747, green: 0.845, blue: 0.301)
    let fernGreen = Color(red: 0.209, green: 0.567, blue: 0.299)
    let holly = Color(red: 0.099, green: 0.36, blue: 0.247)
    let sea = Color(red: 0.135, green: 0.62, blue: 0.617)
    let teal = Color(red: 0.067, green: 0.338, blue: 0.381)
    let sky = Color(red: 0.53, green: 0.847, blue: 0.91)
    let grape = Color(red: 0.348, green: 0.32, blue: 0.59)

    func p(_ x: Double, _ y: Double) -> CGPoint { .init(x: x, y: y) }
    func path(_ points: [Dot], close: Bool = false) -> Path {
        var shape = Path()
        for (j, point) in points.enumerated() {
            let pin = p(point.0, point.1)
            if j == 0 { shape.move(to: pin) } else { shape.addLine(to: pin) }
        }
        if close { shape.closeSubpath() }
        return shape
    }
    func oval(_ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - a, y: y - b, width: 2*a, height: 2*b))
    }
    func round(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(roundedRect: .init(x: x, y: y, width: w, height: h), cornerRadius: r)
    }
    func color(_ shape: Path, _ paint: Color) { canvas.fill(shape, with: .color(paint)) }
    func draw(_ shape: Path, _ shade: Color, _ width: Double = 2.5) {
        canvas.stroke(shape, with: .color(shade), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    func line(_ points: [Dot], _ shade: Color, _ width: Double = 2.5) {
        draw(path(points), shade, width)
    }
    func painted(_ shape: Path, _ top: Color, _ bottom: Color, _ rim: Color, _ width: Double = 2.7) {
        let box = shape.boundingRect
        canvas.fill(shape, with: .linearGradient(Gradient(colors: [top, bottom]),
                    startPoint: p(box.minX,box.minY), endPoint: p(box.midX, box.maxY)))
        draw(shape, rim, width)
    }
    func local(_ x: Double, _ y: Double, _ angle: Double, _ scale: Double = 1, _ block: (Souvenir) -> Void) {
        var copy = canvas
        copy.translateBy(x: x, y: y)
        copy.rotate(by: .degrees(angle))
        copy.scaleBy(x: scale, y: scale)
        block(Souvenir(copy))
    }
    func sparkle(_ x: Double, _ y: Double, _ r: Double) {
        color(path([(x, y - r*1.3), (x+r*0.34, y-r*0.31), (x+r,y),
                    (x+r*0.32, y+r*0.32), (x, y+r*1.36), (x-r*0.37, y+r*0.29),
                    (x-r, y), (x-r*0.33, y-r*0.34)], close: true), apricot)
    }
    func tape(_ x: Double, _ y: Double, _ angle: Double) {
        local(x, y, angle) { pen in
            let edge = pen.path([(-19,-7), (19,-7), (17,-4), (20,-1), (18,2), (20,6),
                                  (-18,6), (-16,3), (-19,0), (-16,-4)], close: true)
            pen.color(edge, straw.opacity(0.81))
            pen.draw(edge, sienna.opacity(0.21), 1.1)
            for x in stride(from: -13.0, through: 14, by: 6.7) {
                pen.line([(x,-4),(x-1,3)], milk.opacity(0.63), 2)
            }
        }
    }
    func leaf(_ x: Double, _ y: Double, _ angle: Double, _ scale: Double, _ dark: Bool = false) {
        local(x, y, angle, scale) { pen in
            var blade = Path()
            blade.move(to: pen.p(0,0))
            blade.addQuadCurve(to: pen.p(0,-27), control: pen.p(-15,-9))
            blade.addQuadCurve(to: pen.p(0,0), control: pen.p(14,-12))
            blade.closeSubpath()
            pen.painted(blade, dark ? pear : straw, dark ? fernGreen : pear, holly, 2.1)
            pen.line([(0,1),(-0.5,-14)], holly.opacity(0.86),1.55)
        }
    }
    func flower(_ x: Double, _ y: Double, _ scale: Double, _ warm: Bool) {
        for i in 0..<5 {
            local(x, y, Double(i)*72 + 7, scale) { pen in
                pen.painted(pen.oval(0,-8,6.5,9), warm ? straw : .white, warm ? coral : pink, warm ? sienna : wine, 1.7)
            }
        }
        painted(oval(x,y,5.6*scale,5.4*scale), milk, .honey, sienna, 1.6*scale)
    }
}

private extension Souvenir {
    // Safi still has the little card that was tied to the shop bell.
    func bell() {
        local(65, 63, -13) { pen in
            pen.painted(pen.oval(0,27,9,10), .honey, apricot, ink)
            pen.painted(pen.oval(0,-39,10,9), straw, .honey, ink)
            pen.painted(pen.oval(0,-40,4.4,4.1), milk, milk, sienna, 1.5)
            var shell = Path()
            shell.move(to: p(-35,18))
            shell.addCurve(to: p(-22,-9), control1: p(-19,6), control2: p(-24,0))
            shell.addCurve(to: p(0,-34), control1: p(-21,-27), control2: p(-14,-34))
            shell.addCurve(to: p(23,-9), control1: p(17,-33), control2: p(22,-21))
            shell.addQuadCurve(to: p(35,18), control: p(23,10))
            shell.addQuadCurve(to: p(-35,18), control: p(0,32))
            pen.painted(shell, straw, apricot, ink, 3.2)
            var trim = Path()
            trim.move(to: p(-30,10))
            trim.addQuadCurve(to: p(29,10), control: p(0,20))
            pen.draw(trim, sienna, 2.6)
            pen.draw(trim.offsetBy(dx: 0, dy: 3), straw, 2)
            var glint = Path()
            glint.move(to: p(-14,-6))
            glint.addQuadCurve(to: p(-6,-25), control: p(-14,-23))
            pen.draw(glint, milk.opacity(0.89), 5.5)
            pen.color(pen.oval(-15,2,3,3), milk)
            pen.painted(pen.oval(0,20,36,6), straw, apricot, ink)
            pen.color(pen.oval(21,19,5,1.4), milk)
        }
        var string = Path()
        string.move(to: p(55,21))
        string.addCurve(to: p(100,55), control1: p(119,-13), control2: p(85,41))
        string.addQuadCurve(to: p(114,33), control: p(137,37))
        string.addQuadCurve(to: p(100,55), control: p(99,26))
        draw(string, sienna, 2.2)
        local(102,49,-25) { pen in
            let tag = pen.path([(-5,0), (5,0), (17,13), (17,58), (-17,58), (-17,13)], close:true)
            pen.painted(tag, milk, .butter, sienna, 2.3)
            pen.painted(pen.oval(0,9,3,3), .white, .honey, sienna,1.5)
            pen.painted(pen.oval(0,30,10,10), straw, apricot,sienna,1.8)
            pen.color(pen.oval(-3,26,3.7,1.9), milk)
            pen.line([(-8,47),(7,47)], sienna,2)
        }
        sparkle(22,23,5)
        sparkle(138,50,5)
    }

    // Fig sets his clocks five minutes fast for Friday tea.
    func fiveMinutes() {
        var chain = Path()
        chain.move(to: p(75,17))
        chain.addCurve(to: p(137,63), control1: p(116,-9), control2: p(148,23))
        chain.addCurve(to: p(145,89), control1: p(132,77), control2: p(118,99))
        draw(chain, sienna, 5.7)
        draw(chain, straw, 2.1)
        painted(oval(74,16,12,11), straw, apricot, ink)
        painted(oval(74,16,6,5), milk, milk, sienna,1.3)
        painted(round(65,19,18,10,3), straw,.honey,ink)
        painted(oval(74,68,42,42), straw, apricot, ink,3.2)
        painted(oval(74,68,36,36), .lagoon,sea,teal,2.2)
        painted(oval(74,68,31.5,31.5), .white, milk,ink,1.9)
        for i in 0..<12 {
            local(74,68,Double(i)*30) { pen in
                let quarter = i.isMultiple(of:3)
                pen.line([(0,-27),(0,quarter ? -22 : -25)],quarter ? ink : sienna, quarter ? 3.4 : 2)
            }
        }
        line([(89,78),(74,68),(84.6,49.5)],ink,4)
        painted(oval(74,68,4,4), straw,coral,ink,1.7)
        color(oval(59,43,4,1.5), .white.opacity(0.78))
        sparkle(30,29,7.2)
        sparkle(132,49,6.5)
        sparkle(24,83,4.7)
    }

    // A route through the flowers, with no shortcuts.
    func longWay() {
        local(78,58, -8) { pen in
            let a = pen.path([(-60,-34),(-21,-42),(-21,33),(-60,40)],close:true)
            let b = pen.path([(-21,-42),(20,-34),(20,42),(-21,33)],close:true)
            let c = pen.path([(20,-34),(60,-41),(60,33),(20,42)],close:true)
            pen.painted(a, milk, .butter, sienna,2)
            pen.painted(b, .butter, straw, sienna,2)
            pen.painted(c, .white, .butter, sienna,2)
            pen.line([(-55,18),(-31,14),(-27,-35)],sea.opacity(0.55),3)
            pen.line([(-15,28),(-13,17),(11,20),(14,0),(52,-5)],pear,4)
            var route = Path()
            route.move(to: p(-47,25))
            route.addCurve(to: p(-23,-14), control1: p(-34,2), control2: p(-49,-29))
            route.addCurve(to: p(31,-8), control1: p(4,2), control2: p(7,12))
            pen.canvas.stroke(route, with:.color(wine), style:.init(lineWidth:3.4,lineCap:.round,dash:[3,6]))
            pen.painted(pen.oval(-47,25,4,4), pink, coral, wine,1.5)
            pen.painted(pen.round(24,-22,21,16,2), milk,.butter,sienna,2.1)
            pen.painted(pen.path([(20,-20),(34,-33),(49,-20)],close:true),pink,coral,wine,2)
            pen.color(pen.round(31,-15,6,9,2), sienna)
            pen.leaf(1,-15,52,0.63,true)
            pen.flower(-3,-20,0.71,false)
            pen.flower(-42,0,0.6,true)
        }
        leaf(115,92,51,1.0,true)
        flower(115,91,0.95,false)
        flower(139,85,0.65,true)
    }

    func fern() {
        var spine = Path()
        spine.move(to: p(51,104))
        spine.addCurve(to: p(99,14), control1: p(82,60), control2: p(57,24))
        draw(spine, holly,4.8)
        draw(spine, pear,1.9)
        leaf(94,16,76,0.78,true)
        leaf(81,27,-20,0.74)
        leaf(79,28,82,0.87,true)
        leaf(73,39,-45,1.08,true)
        leaf(74,40,71,1.12)
        leaf(70,54,-56,1.26)
        leaf(70,55,69,1.27,true)
        leaf(66,69,-52,1.33,true)
        leaf(66,70,67,1.37)
        leaf(59,84,-54,1.15)
        leaf(59,84,70,1.2,true)
        var curl = Path()
        curl.move(to:p(87,98))
        curl.addCurve(to:p(122,46), control1:p(124,86),control2:p(92,46))
        curl.addCurve(to:p(115,61), control1:p(140,46),control2:p(119,76))
        curl.addQuadCurve(to:p(123,56),control:p(113,53))
        draw(curl,holly,5.3)
        draw(curl,pear,2.3)
        tape(65,96,10)
        sparkle(31,32,5)
    }
}

private extension Souvenir {
    func berry(_ x: Double, _ y: Double, _ radius: Double) {
        painted(oval(x,y,radius,radius), grape, Color(red:0.15,green:0.22,blue:0.50), teal, 1.6)
        color(oval(x-radius*0.31, y-radius*0.42,radius*0.36,radius*0.22), sky)
        color(oval(x+radius*0.42,y+radius*0.2,radius*0.33,radius*0.28), .cocoa.opacity(0.51))
    }

    func blueberrySky() {
        local(78,60,8.3) { pen in
            pen.painted(round(-59,-41,118,85,2.5), .white,milk,sienna,2)
            pen.color(round(-53,-35,106,68,2), .butter.opacity(0.7))
            // Dots of blueberry ink instead of blue sky.
            for j in 0...2 {
                for i in 0...8 {
                    let shift = (i+j).isMultiple(of: 2)
                    let x = -46.0 + Double(i)*11.5
                    let y = -28.4 + Double(j)*11.5 + (shift ? -0.9 : 0.9)
                    pen.berry(x,y,shift ? 4.1 : 5.1)
                }
            }
            pen.color(path([(-53,18),(-28,15),(-4,20),(22,14),(53,12),(53,33),(-53,33)], close:true), pear)
            pen.painted(round(-29,-3,58,30,2), milk,.butter,ink,2.3)
            pen.painted(round(-8,8,14,19,5), .lagoon,sea,teal,2)
            pen.painted(round(-23,10,10,9,2), straw, .honey,sienna,1.6)
            pen.painted(round(12,10,10,9,2), straw, .honey,sienna,1.6)
            for n in 0..<7 {
                let x = Double(n)*9.2 - 32.2
                let a = round(x,-10,9.2,15,3.8)
                pen.painted(a, n.isMultiple(of:2) ? pink : milk, n.isMultiple(of:2) ? coral : straw,sienna,1.5)
            }
            pen.flower(-38,14,0.47,false)
            pen.flower(39,16,0.53,true)
        }
        leaf(32,85,-56,0.83,true)
        berry(31,88,10)
        berry(48,93,11)
        berry(36,102,9)
        tape(102,23,12)
    }

    func harvest() {
        // A tiny cutting from Simsim's date harvest.
        var stem = Path()
        stem.move(to:p(36,89))
        stem.addQuadCurve(to:p(123,17),control:p(81,31))
        draw(stem, sienna,5.4)
        draw(stem, apricot,2.1)
        line([(102,27),(99,62)],sienna,4)
        line([(86,37),(69,63)],sienna,4)
        line([(112,22),(127,58)],sienna,4)
        for i in 0..<6 {
            leaf(106 - Double(i)*11,24+Double(i)*5, -56 - Double(i)*3,0.84 + Double(i)*0.038,i.isMultiple(of:2))
        }
        for (x,y,angle) in [(95.0,75.0,13.0),(128,68,-21),(64,80,25),(37,88,-12)] {
            local(x,y,angle) { pen in
                pen.painted(pen.oval(0,0,14,23), apricot,sienna,ink,2.6)
                pen.painted(pen.oval(0,-20,6,3.2), straw, .honey, sienna,2)
                var furrow = Path()
                furrow.move(to:p(3,-14))
                furrow.addCurve(to:p(5,14),control1:p(8,-4),control2:p(-1,5))
                pen.draw(furrow,ink.opacity(0.53),1.8)
                pen.draw(furrow.offsetBy(dx:-2,dy:-1.2),.honey.opacity(0.8),1.8)
                pen.color(pen.oval(-6,-7,2.6,6), milk.opacity(0.8))
                pen.color(pen.oval(-7,4,1.9,2.4),straw)
            }
        }
        sparkle(141,24,5)
        sparkle(115,100,4.8)
    }

    // Hiba's pressed rose, complete with a loose petal on the paper.
    func pressedRose() {
        var stem = Path()
        stem.move(to:p(46,105))
        stem.addCurve(to:p(103,38),control1:p(72,97),control2:p(69,54))
        draw(stem, holly,5)
        draw(stem, pear,2)
        leaf(75,70,-45,1.44,true)
        leaf(76,68,86,1.47)
        leaf(62,92,75,1.38,true)
        leaf(59,92,-58,1.2)
        leaf(88,52,92,1.21,true)
        local(99,37,18) { pen in
            for (x,y,a) in [(0.0,0.0,0.0),(-13,0,-60),(14,0,70),(5,9,147),(-5,9,-140)] {
                pen.local(x,y,a) { petal in
                    let petalPath = petal.oval(0,-9,16,17)
                    petal.painted(petalPath,pink,coral,wine,2.4)
                    var vein = Path()
                    vein.move(to: p(-10,-15))
                    vein.addQuadCurve(to:p(1,-22),control:p(-7,-22))
                    petal.draw(vein,milk.opacity(0.73),2.3)
                }
            }
            pen.painted(oval(0,0,18,15),pink,coral,wine,2.2)
            var center = Path()
            center.move(to:p(-16,-6))
            center.addCurve(to:p(13,-6),control1:p(-3,-2),control2:p(16,10))
            center.addCurve(to:p(-4,-5),control1:p(14,-15),control2:p(-1,-15))
            center.addQuadCurve(to:p(0,11),control:p(-16,-4))
            pen.draw(center, wine,2.5)
            pen.line([(0,0),(4,-5),(7,-4)],milk.opacity(0.85),2.6)
        }
        local(128,84,-25) { pen in
            var petal = Path()
            petal.move(to:p(0,14))
            petal.addCurve(to:p(-8,-6), control1:p(-11,9),control2:p(-13,-2))
            petal.addQuadCurve(to:p(7,-4),control:p(-1,-12))
            petal.addQuadCurve(to:p(0,14),control:p(14,8))
            pen.painted(petal,pink,coral,wine,1.9)
        }
        tape(53,98,17)
        sparkle(51,26,5.2)
    }

    func lemonPeel() {
        draw(oval(81,93,63,12), sky,3)
        draw(oval(81,92,47,7), sea,2.8)
        line([(77,15),(77,81)],sienna,4.7)
        painted(path([(77,17),(108,12),(102,22),(108,28),(77,31)],close:true),pink,coral,wine,2)
        var sail = Path()
        sail.move(to:p(71,22))
        sail.addQuadCurve(to:p(34,61),control:p(49,29))
        sail.addLine(to:p(71,56))
        sail.closeSubpath()
        painted(sail,.white,.butter,sienna,2.5)
        line([(50,48),(65,34),(65,51)],.white,3.2)
        var peel = Path()
        peel.move(to:p(26,68))
        peel.addQuadCurve(to:p(131,55), control:p(72,94))
        peel.addCurve(to:p(26,68),control1:p(125,109),control2:p(50,111))
        painted(peel,straw,.honey,sienna,3)
        var pith = Path()
        pith.move(to:p(31,73))
        pith.addQuadCurve(to:p(126,61),control:p(77,95))
        draw(pith,milk,4)
        for (x,y) in [(64.0,90.0),(75,90),(79,95),(85,87),(92,91),(103,84),(111,79)] {
            color(oval(x,y,1.4,1.4),apricot)
        }
        leaf(128,58,34,1.0,true)
        sparkle(28,32,5.4)
        sparkle(113,42,4.4)
        color(oval(18,63,2.5,3),sky)
    }

    func twoForks() {
        let steel = Color(red:0.39,green:0.48,blue:0.57)
        for (x,a) in [(81.0,-26.0),(77,25)] {
            local(x,57,a) { pen in
                pen.painted(round(-4.5,-18,9,72,4.4),.white,sky,teal,2)
                pen.line([(0,33),(0,47)],milk.opacity(0.83),2.1)
                pen.painted(oval(0,-22,10,10),milk,sky,teal,2)
                for u in [-8.8,0.0,8.8] {
                    pen.line([(u,-46),(u,-24)],teal,5.9)
                    pen.line([(u,-46),(u,-24)],.white,2.1)
                }
                pen.line([(-6,-19),(5,-16)],steel,1.5)
                pen.painted(oval(0,44,3,5),straw,.honey,sienna,1.3)
            }
        }
        local(80,59,4,1.07) { pen in
            pen.painted(path([(-3,0),(-26,22),(-14,21),(-11,28),(4,2)],close:true),pink,coral,wine,2)
            pen.painted(path([(-3,0),(21,25),(20,15),(30,12),(4,-3)],close:true),pink,coral,wine,2)
            for i in [-1.0,1.0] {
                pen.local(14*i,-5, -18*i) { bow in
                    bow.painted(oval(0,0,15,10),pink,coral,wine,2)
                    bow.line([(-8*i,3),(4*i,-2)],wine,1.9)
                    bow.color(oval(i*4,-5,5,1.8),milk.opacity(0.79))
                }
            }
            pen.painted(round(-6,-7,12,14,4),pink,coral,wine,2)
        }
        var cherry = Path()
        cherry.move(to:p(132,77))
        cherry.addQuadCurve(to:p(145,46),control:p(131,55))
        draw(cherry,holly,3.2)
        leaf(141,51,-62,0.71,true)
        painted(oval(132,82,11.2,10.4),coral,wine,ink,2.4)
        color(oval(129,78,3,2.1),milk)
        sparkle(30,49,5.2)
        sparkle(78,21,4.2)
    }
}
