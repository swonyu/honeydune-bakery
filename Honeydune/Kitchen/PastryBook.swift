import Foundation

/// A crate holds a single ingredient. An ingredient combines with dough only
/// after it is ready to be folded in, independent of who did the prep.
enum Ingredient: Int, Sendable, CaseIterable, Codable, Hashable {
    case dough, berry, pistachio, tea, dates, rose, lemon, carob, cream

    var label: String {
        switch self {
        case .dough: "Dough"
        case .berry: "Berries"
        case .pistachio: "Pistachios"
        case .tea: "Tea"
        case .dates: "Dates"
        case .rose: "Roses"
        case .lemon: "Lemons"
        case .carob: "Carob"
        case .cream: "Cream"
        }
    }
    var color: Int {
        switch self {
        case .dough: 0xffc466
        case .berry: 0xe82d48
        case .pistachio: 0x8bbb42
        case .tea: 0xef8741
        case .dates: 0x914425
        case .rose: 0xf35078
        case .lemon: 0xffd30f
        case .carob: 0x73332a
        case .cream: 0x68cbea
        }
    }
}

enum Machine: Int, Sendable, CaseIterable, Codable, Hashable {
    case oven, press, board, kettle, mixer

    var label: String {
        switch self {
        case .oven: "Oven"
        case .press: "Blender"
        case .board: "Board"
        case .kettle: "Kettle"
        case .mixer: "Mixer"
        }
    }
    var verb: String {
        switch self {
        case .oven: "Bake"
        case .press: "Blend"
        case .board: "Chop"
        case .kettle: "Simmer"
        case .mixer: "Whisk"
        }
    }
    var hot: Bool { self == .oven || self == .kettle }
    var needsChef: Bool { self == .board }
    /// Integer sixtieths keep progress identical across display refresh rates.
    var ticks: Int {
        switch self {
        case .oven: 201
        case .press: 144
        case .board: 86
        case .kettle: 181
        case .mixer: 132
        }
    }
    var color: Int {
        switch self {
        case .oven: 0xdf5b36
        case .press: 0x198f98
        case .board: 0xdf8c32
        case .kettle: 0x268387
        case .mixer: 0xe14c79
        }
    }
}

enum Worktop: Sendable, Hashable, Codable {
    case crate(Ingredient)
    case tool(Machine)
    case bell
    case counter
    case compost
    case skyTray

    var title: String {
        switch self {
        case .crate(let kind): kind.label
        case .tool(let tool): tool.label
        case .bell: "Serve"
        case .counter: "Counter"
        case .compost: "Compost"
        case .skyTray: "Sky tray"
        }
    }

    var verb: String {
        switch self {
        case .crate(let ingredient): ingredient.label
        case .tool(let tool): tool.verb
        case .bell: "Serve"
        case .counter: "Set down"
        case .compost: "Clear"
        case .skyTray: "Send"
        }
    }
}

extension Treat {
    /// This single source feeds the printed recipe, the guide arrows, machine
    /// validation, and the checks for a menu that can actually be cooked.
    var method: [Worktop] {
        switch self {
        case .croissant: [.crate(.dough),.tool(.oven)]
        case .milk: [.crate(.berry),.tool(.press)]
        case .roll: [.crate(.pistachio),.tool(.board),.crate(.dough),.tool(.oven)]
        case .karak: [.crate(.tea),.tool(.kettle)]
        case .tart: [.crate(.berry),.tool(.board),.crate(.dough),.tool(.oven)]
        case .bun: [.crate(.dates),.tool(.board),.crate(.dough),.tool(.oven)]
        case .macaron: [.crate(.rose),.tool(.mixer),.tool(.oven)]
        case .lemonade: [.crate(.lemon),.tool(.board),.tool(.press)]
        case .fudge: [.crate(.carob),.tool(.kettle),.tool(.mixer)]
        case .cake: [.crate(.cream),.tool(.mixer),.crate(.dough),.tool(.oven)]
        }
    }
    var title: String { name.english }
    var prep: Ingredient {
        if case .crate(let item) = method[0] { return item }
        return .dough
    }
    var steps: [Worktop] { method + [.bell] }
    var kitchenInk: Int { prep.color }
}

/// There are two possible uses of raw strawberries. A berry can become milk
/// until a player decides to cut it. No item is secretly tied to an order.
enum Parcel: Sendable, Hashable, Codable {
    case raw(Ingredient)
    case filling(Treat)
    case prepared(Treat)
    case plate(Treat)
    case burnt

    var title: String {
        switch self {
        case .raw(let item): item.label
        case .filling(let dish):
            switch dish {
            case .roll: "Chopped nuts"
            case .tart: "Cut berries"
            case .bun: "Chopped dates"
            case .cake: "Whipped cream"
            default: dish.title
            }
        case .prepared(let dish):
            switch dish {
            case .lemonade: "Lemon slices"
            case .fudge: "Melted carob"
            case .macaron: "Rose batter"
            default: "Unbaked \(dish.title.lowercased())"
            }
        case .plate(let result): result.title
        case .burnt: "Burnt"
        }
    }

    var finished: Treat? {
        if case .plate(let food) = self { return food }
        return nil
    }

    func advance(at tool: Worktop) -> Parcel? {
        switch (self,tool) {
        case (.raw(.dough),.tool(.oven)): .plate(.croissant)
        case (.raw(.berry),.tool(.press)): .plate(.milk)
        case (.raw(.berry),.tool(.board)): .filling(.tart)
        case (.raw(.pistachio),.tool(.board)): .filling(.roll)
        case (.raw(.dates),.tool(.board)): .filling(.bun)
        case (.raw(.cream),.tool(.mixer)): .filling(.cake)
        case (.raw(.tea),.tool(.kettle)): .plate(.karak)
        case (.raw(.rose),.tool(.mixer)): .prepared(.macaron)
        case (.raw(.lemon),.tool(.board)): .prepared(.lemonade)
        case (.raw(.carob),.tool(.kettle)): .prepared(.fudge)
        case (.filling(let dish),.crate(.dough)): .prepared(dish)
        case (.prepared(.lemonade),.tool(.press)): .plate(.lemonade)
        case (.prepared(.fudge),.tool(.mixer)): .plate(.fudge)
        case (.prepared(let dish),.tool(.oven)) where [.cake,.tart,.bun,.roll,.macaron].contains(dish): .plate(dish)
        default: nil
        }
    }

    /// Returns the index in a recipe's steps that is next for this item.
    func stage(for dish: Treat) -> Int? {
        switch self {
        case .raw(let item) where item == dish.prep: 1
        case .filling(let target) where target == dish: 2
        case .prepared(let target) where target == dish: dish.method.count - 1
        case .plate(let target) where target == dish: dish.method.count
        default: nil
        }
    }

    var destinations: [Worktop] {
        switch self {
        case .raw(.berry): [.tool(.press), .tool(.board)]
        case .raw(let kind): Treat.allCases.first { $0.prep == kind }.map { [$0.method[1]] } ?? []
        case .filling: [.crate(.dough)]
        case .prepared(let dish): [dish.method[dish.method.count-1]]
        case .plate: [.bell]
        case .burnt: [.compost]
        }
    }
}

