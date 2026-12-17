import Foundation
import simd

struct Kitchen: Identifiable, Sendable {
    let id: Int
    let title: String
    let note: String
    let menu: [Treat]
    let seconds: Int
    let goals: [Int]
    let blueprints: [String]
    let tools: [Worktop?]
    let start: [Int]
    let floor: FloorPlan
    let water: UInt64
    let wind: [SIMD2<Float>]
    let ports: [Int]
    let carousel: [Int]
    let rotation: Int
    let mist: Int
    var district: District { District(rawValue:(id-1)/6) ?? .palm }
    var localNumber: Int { 1+(id-1)%6 }
    var night: Bool { district == .palace || id == 12 || id == 18 || id == 24 }
    var bridge: Bool { !ports.isEmpty }
    var busy: Bool { rotation != 0 || bridge || mist != 0 }
    var goal: Int { goals[0] }
    var teamNote: String {
        switch id {
        case 2: "Take a ticket each. Blend the berries for milk and bake the dough for a croissant."
        case 17: "Tap Pass to send food to your partner. Dishes you both handle earn extra points."
        case 22: "Ride the trade winds. Leave a clear path for your partner."
        case 24: "Watch the hot kettles. Whoever’s closest can collect the next batch."
        case 26: "Follow the crates around the court. Take opposite sides to save time."
        default: note
        }
    }
    var arc: String { "\(district.id+1)·\(localNumber)" }

    init(_ id:Int, _ name:String, _ menu:[Treat], _ seconds:Int, _ goals:[Int], _ note:String, _ rows:[String],
         rotate:Int = 0, mist:Int = 0) {
        self.id=id
        title=name
        self.menu=menu
        self.seconds=seconds
        self.goals=goals
        self.note=note
        blueprints=rows
        var mask:UInt64 = 0
        var water:UInt64 = 0
        var grid=[Worktop?](repeating:nil,count:63)
        var starts=[0,0], ports=[Int](), baskets=[Int]()
        var current=Array(repeating:SIMD2<Float>.zero,count:63)
        for (n,mark) in rows.joined().prefix(63).enumerated() {
            switch mark {
            case "s": starts[0]=n
            case "i": starts[1]=n
            case "!": grid[n] = .bell
            case "#": grid[n] = .counter
            case "x": grid[n] = .compost
            case "*": grid[n] = .skyTray; ports.append(n)
            case "~":
                water |= UInt64(1)<<n
                mask |= UInt64(1)<<n
            case "o": grid[n] = .tool(.oven)
            case "b": grid[n] = .tool(.press)
            case "c": grid[n] = .tool(.board)
            case "k": grid[n] = .tool(.kettle)
            case "m": grid[n] = .tool(.mixer)
            case "D": grid[n] = .crate(.dough)
            case "B": grid[n] = .crate(.berry)
            case "P": grid[n] = .crate(.pistachio)
            case "T": grid[n] = .crate(.tea)
            case "F": grid[n] = .crate(.dates)
            case "R": grid[n] = .crate(.rose)
            case "L": grid[n] = .crate(.lemon)
            case "C": grid[n] = .crate(.carob)
            case "W": grid[n] = .crate(.cream)
            case ">": current[n] = SIMD2(1,0)
            case "<": current[n] = SIMD2(-1,0)
            case "^": current[n] = SIMD2(0,-1)
            case "v": current[n] = SIMD2(0,1)
            default: break
            }
            if let station=grid[n] {
                mask |= UInt64(1)<<n
                if case .crate = station { baskets.append(n) }
            }
        }
        self.tools=grid
        start=starts
        self.ports=ports
        self.floor=FloorPlan(blocked:mask)
        self.water=water
        wind=current
        carousel=rotate == 0 ? [] : baskets
        rotation=rotate*60
        self.mist=mist*60
    }

    func stations(_ kind:Worktop) -> [Int] {
        tools.indices.filter { tools[$0] == kind }
    }

    func sides(of cell:Int) -> [Int] {
        var steps=[Int]()
        if cell%7 != 0 && floor.walkable(cell-1) { steps.append(cell-1) }
        if cell%7 != 6 && floor.walkable(cell+1) { steps.append(cell+1) }
        if floor.walkable(cell-7) { steps.append(cell-7) }
        if floor.walkable(cell+7) { steps.append(cell+7) }
        return steps
    }

    func stars(for served:Int) -> Int { goals.filter { served >= $0 }.count }

    /// Authoring checks. A two-roof kitchen has one chef and one reachable
    /// cable-car terminus per roof, even in its hardest rotation.
    var issues: [String] {
        var problems=[String]()
        let symbols=Set(".si!#x*~obckmDBPTFRLCW><^v")
        if blueprints.count != 9 || blueprints.contains(where:{$0.count != 7}) { problems.append("size") }
        let letters=Array(blueprints.joined())
        if !Set(letters).isSubset(of:symbols) { problems.append("unknown symbol") }
        for s in ["s","i"] where letters.filter({String($0)==s}).count != 1 { problems.append("missing chef \(s)") }
        if startsCollide || !start.allSatisfy(floor.walkable) { problems.append("blocked spawn") }
        if goals.count != 3 || goals != goals.sorted() || Set(goals).count != 3 || goals.first ?? 0 < 1 {
            problems.append("goals")
        }
        if menu.isEmpty || menu.count != Set(menu).count { problems.append("menu") }
        if stations(.compost).isEmpty { problems.append("no compost") }
        if rotation > 0 && carousel.count < 2 { problems.append("carousel") }
        if ports.count != 0 && ports.count != 2 { problems.append("ports") }
        let origins=start.map(FloorPlan.center)
        func accessible(_ side:Int, _ tile:Int) -> Bool {
            floor.route(from:origins[side],to:sides(of:tile)) != nil
        }
        for dish in menu {
            for tool in dish.steps where !tools.contains(tool) { problems.append("missing \(tool.title)") }
        }
        for (index, tool) in tools.enumerated() where tool != nil {
            if !accessible(0,index) && !accessible(1,index) { problems.append("sealed \(index)") }
        }
        for side in 0..<2 {
            if !stations(.compost).contains(where:{ accessible(side,$0) }) {
                problems.append("no compost for chef \(side)")
            }
            if bridge && !ports.contains(where:{ accessible(side,$0) }) { problems.append("no port for chef \(side)") }
        }
        if !bridge && floor.route(from:origins[0],to:[start[1]]) == nil { problems.append("no crossing") }
        return problems
    }

    private var startsCollide: Bool { start[0]==start[1] }
}

enum ServiceBook {
    static func kitchen(_ id:Int) -> Kitchen {
        all[min(max(1,id),all.count)-1]
    }
    static let all = palms + roses + pier + sky + court

    static let palms: [Kitchen] = [
        Kitchen(1,"First bell",[.croissant],70,[2,4,7],
                "Tap the dough, then the oven. Ring the bell with a warm croissant.",[
            "~~#!#~~",
            "~.....~",
            "#.....#",
            "D.....o",
            "#.s.i.#",
            ".......",
            "#.....#",
            "~..x..~",
            "~~...~~"
        ]),
        Kitchen(2,"Strawberry tide",[.milk,.croissant],80,[3,6,9],
                "Blend berries for pink milk. Switch chefs while the oven runs.",[
            "~##!##~",
            ".......",
            "B.....b",
            ".......",
            "#.s.i.#",
            ".......",
            "D.....o",
            ".......",
            "~..x..~"
        ]),
        Kitchen(3,"Tea at ten",[.karak,.croissant,.milk],83,[4,7,10],
                "Simmer tea in the turquoise kettle. Hot drinks can scorch.",[
            "~#.!..#",
            "T.....D",
            ".......",
            "#.k.o.#",
            ".s...i.",
            ".......",
            "#..#..b",
            "B.....#",
            "~..x..~"
        ]),
        Kitchen(4,"Little orchard",[.tart,.milk,.croissant],95,[4,6,9],
                "Chop berries for a tart. Take them straight to the blender for milk.",[
            "~.#!#.~",
            "#.....#",
            "B.....D",
            "..#.#..",
            "c.s.i.o",
            "..#.#..",
            "#.....#",
            "...b...",
            "~.x...~"
        ]),
        Kitchen(5,"A gift of dates",[.bun,.karak,.croissant],96,[4,7,10],
                "Cut dates on the board and fold them into dough. Bake them into buns.",[
            "D#.!..k",
            ".......",
            "..##..#",
            "o....iT",
            "#..#..#",
            "F.s...o",
            "..##...",
            ".......",
            "c..x..#"
        ]),
        Kitchen(6,"The spice round",[.bun,.milk,.tart,.karak],105,[5,8,11],
                "The supply baskets change places when their little wheels start to turn.",[
            "~#.!..~",
            "k.....o",
            "..#.#..",
            "F.....B",
            ".s.c.i.",
            "T.....D",
            "..#.#..",
            "b.....#",
            "~..x..~"
        ],rotate:17)
    ]

    static let roses: [Kitchen] = [
        Kitchen(7,"Rose petals",[.macaron,.milk,.croissant],92,[4,7,10],
                "Whisk rose petals, then bake the pink batter into a macaron.",[
            "~~.!..~",
            "#.....D",
            "R..#..o",
            ".......",
            ".s.m.i.",
            ".......",
            "B..#..b",
            "#.....#",
            "~..x..~"
        ]),
        Kitchen(8,"Pistachio lane",[.roll,.tart,.macaron],105,[4,6,9],
                "Cut pistachios on the board before you add the dough.",[
            "#!....o",
            "...#...",
            "D..#..R",
            "..i..m#",
            "...c...",
            "#o..s..",
            "P..#..B",
            "...#...",
            "~..x..~"
        ]),
        Kitchen(9,"Pink shortcuts",[.milk,.macaron,.roll,.croissant],94,[5,8,11],
                "Follow the arrows on the rugs for a little extra speed.",[
            "~#.!..#",
            "m.....b",
            "..>>>..",
            "P.s...B",
            "#.c.#.D",
            "R...i.o",
            "..<<<..",
            ".......",
            "~..x..~"
        ]),
        Kitchen(10,"Over the souk",[.croissant,.milk,.macaron],106,[4,7,9],
                "Send food across the canal on a sky tray. The chef on the other roof can collect it.",[
            "#D.~.!#",
            "...~...",
            "B..~..o",
            ".s.~.i.",
            "..*~*..",
            "R..~..b",
            "...~...",
            "m..~..#",
            ".x.~.x."
        ]),
        Kitchen(11,"Meringue ring",[.macaron,.tart,.roll,.karak],110,[5,8,10],
                "Put spare food on a plain counter. Both chefs can pick it up.",[
            "o#.!.#k",
            ".......",
            "P..c..B",
            ".s....#",
            "D.#~#.T",
            "#....i.",
            "m..#..R",
            ".......",
            "o#.x.##"
        ],rotate:18),
        Kitchen(12,"Lantern fair",[.macaron,.tart,.roll,.bun,.milk],112,[5,8,11],
                "A ribbon of steam rolls over the rugs. Give it room or dash across.",[
            "~#.!.#~",
            "B.....P",
            "..o.o..",
            "F.s...R",
            "#..#..#",
            "m...i.c",
            "..D.b..",
            ".......",
            "~..x..~"
        ],mist:14)
    ]


    static let pier: [Kitchen] = [
        Kitchen(13,"Salt and citrus",[.lemonade,.milk,.karak],95,[5,8,11],
                "Slice the lemons on the board, then fizz them up in the blender.",[
            "~~.!.~~",
            "k.....b",
            "..#.#..",
            "L.s.i.B",
            "...c...",
            "T.....#",
            "~.#.#.~",
            "b.....x",
            "~.....~"
        ]),
        Kitchen(14,"Double mooring",[.lemonade,.croissant,.roll,.milk],105,[5,8,11],
                "Two bells, one queue. Use the closer bell for each order.",[
            "!#...#b",
            "..>>>..",
            "P..~..D",
            "..s~..#",
            "c.....o",
            "#..~i..",
            "B..~..L",
            "..<<<..",
            "x#...#!"
        ]),
        Kitchen(15,"Lemon ferry",[.lemonade,.tart,.milk],112,[4,7,10],
                "Prep on one dock, cook on the other. A full landing pad blocks the sky tray.",[
            "##B.L#x",
            ".s.....",
            ".c...c.",
            "...*...",
            "~~~~~~~",
            "...*...",
            ".D...b.",
            ".....i.",
            "x#o.!##"
        ]),
        Kitchen(16,"Wind in the sails",[.lemonade,.bun,.karak,.macaron],108,[5,8,11],
                "Use the long rugs along the sides to carry dishes back to the bell.",[
            "T..!..#",
            ".^.k.^L",
            ".^...^c",
            "R^.s.^.",
            ".^.#.^D",
            "m^.i.^.",
            ".^...^b",
            ".^...^F",
            "#o.x.#~"
        ],rotate:15),
        Kitchen(17,"The pearl dive",[.roll,.lemonade,.tart,.macaron],111,[5,8,11],
                "Tap Pass to send a plate to your other chef. A dish they both handle earns extra points.",[
            "B..!..o",
            "...#...",
            "L.~#~.D",
            ".s...i.",
            "c..#..m",
            "..>>>..",
            "P.~#~.R",
            "...#...",
            "b..x..o"
        ],mist:13),
        Kitchen(18,"Moonlit regatta",[.lemonade,.macaron,.bun,.milk,.tart],120,[5,8,11],
                "The fruit crates rotate. Save an empty counter as a spot for the next filling.",[
            "~.#!#.~",
            "B.....R",
            ".#...#.",
            "F..c..D",
            ".s...i.",
            "b..o..m",
            ".#...#.",
            "L.....o",
            "~..x..~"
        ],rotate:16,mist:17)
    ]

    static let sky: [Kitchen] = [
        Kitchen(19,"Cocoa clouds",[.fudge,.karak,.lemonade],100,[5,7,10],
                "Melt the carob in the kettle. Whisk it into fudge before it sets.",[
            "~..!..~",
            ".c...b.",
            "#..#..#",
            "L..k..C",
            ".s...i.",
            "#..m..T",
            ".......",
            ".#...#.",
            "~..x..~"
        ]),
        Kitchen(20,"Porcelain steps",[.fudge,.roll,.milk,.bun],110,[5,8,11],
                "Use a counter as a handoff point on the way through the stairs.",[
            "k#.!.#b",
            "....i..",
            ".#..#.C",
            "D.....#",
            "#..c..F",
            "P...#..",
            "..#..#B",
            ".s.....",
            "o#.x.#m"
        ],mist:13),
        Kitchen(21,"Two chimneys",[.fudge,.macaron,.lemonade,.milk],125,[5,7,10],
                "Send melted carob or whisked petals to the other chimney. Only one tray can fly at a time.",[
            "C..~.!#",
            "..k~...",
            "B..~..o",
            ".s.~.i.",
            "m.*~*.m",
            "R..~..#",
            "..c~..b",
            "L..~...",
            ".x.~.x."
        ]),
        Kitchen(22,"The weavers",[.fudge,.karak,.tart,.macaron],110,[5,8,11],
                "Ride the trade winds. Leave a clear lane for your other chef.",[
            "m#.!.#k",
            "..>>>..",
            "C..#..R",
            ".s...i.",
            "o.###.c",
            ".......",
            "D..#..B",
            "..<<<..",
            "T..x..o"
        ],rotate:13),
        Kitchen(23,"The warm spring",[.roll,.fudge,.lemonade,.bun],119,[5,8,11],
                "Steam slows a running chef. A dash keeps your feet dry.",[
            "P..!..o",
            ".#...#.",
            ".^.k.vL",
            "F^...v.",
            "c^.s.vb",
            ".^.i.v.",
            "C^.m.vD",
            ".#...#.",
            "o..x..#"
        ],mist:10),
        Kitchen(24,"Cloud nine",[.fudge,.tart,.lemonade,.karak,.roll],118,[6,9,12],
                "Hot kettles need attention. Switch to the nearer chef if another batch is ready.",[
            "~##!##~",
            "B.....L",
            "..c.k..",
            "D.s...T",
            "#..~..#",
            "P...i.C",
            "..o.b..",
            "m.....k",
            "~##x##~"
        ],rotate:16,mist:14)
    ]

    static let court: [Kitchen] = [
        Kitchen(25,"A wish in gold",[.cake,.croissant,.macaron],110,[5,8,11],
                "Whip cream, fold in dough and bake a star cake.",[
            "~#.!..#",
            "W.....R",
            "..m.m..",
            ".....i.",
            "#..D..#",
            ".s.....",
            "..o.o..",
            ".......",
            "~..x..~"
        ]),
        Kitchen(26,"Starlight carousel",[.cake,.lemonade,.fudge,.macaron],114,[5,8,11],
                "Follow the crates around the court. Switch cooks to reach the far side.",[
            "m..!..k",
            "..>>>..",
            "W..#..C",
            ".s.o.i.",
            "D.....L",
            ".#.m.#.",
            "R..#..b",
            "..<<<..",
            "c..x..o"
        ],rotate:11),
        Kitchen(27,"Crescent courtyard",[.bun,.cake,.roll,.karak],126,[5,8,10],
                "Both roofs have an oven. Plan your transfers before the next sky tray flies.",[
            "F.#~.!D",
            "...~...",
            "c.o~..k",
            ".s.~.i.",
            "D.*~*.o",
            "...~..T",
            "P.m~...",
            "...~..W",
            ".x.~.x."
        ]),
        Kitchen(28,"Velvet ribbons",[.tart,.cake,.fudge,.milk,.lemonade],117,[6,9,12],
                "A second bell opens on the south side. Pass a tray across the middle for a team tip.",[
            "B#.!..m",
            ".......",
            "c.>~<.D",
            ".s...i.",
            "W.b#k.L",
            "..>>>..",
            "C.#~#.o",
            ".......",
            "x..!..o"
        ],mist:10),
        Kitchen(29,"A feast of lights",[.macaron,.fudge,.cake,.roll,.bun,.lemonade],125,[6,9,12],
                "Open the next ticket early with a fast handoff. Carry the first dish to the gold bell.",[
            "#.#!#.#",
            "L.....W",
            "..c.b..",
            "C.s...F",
            "k..D..o",
            "P...i.R",
            "..m.o..",
            ".......",
            "#..x..#"
        ],rotate:13,mist:12),
        Kitchen(30,"A table for everyone",[.cake,.tart,.croissant,.karak,.lemonade,.macaron,.fudge,.roll,.bun,.milk],
                145,[7,11,15],"It's the whole menu tonight. Ring either bell and see how long you can keep the chain going.",[
            "D.b!k.T",
            "..>>>..",
            "W..m..R",
            ".s...i.",
            "P.o#c.F",
            ".......",
            "B..o..C",
            "..<<<..",
            "x..!..L"
        ],rotate:15,mist:13)
    ]
}

