import Foundation
import simd

/// The same two regulars from the shop take turns behind the pass.
enum PastryChef: Int, CaseIterable, Codable, Sendable {
    case safi, inky

    var name: String { self == .safi ? "Safi" : "Inky" }
    var cloth: Int { self == .safi ? 0x0eafa7 : 0xf4544d }
    var ribbon: Int { self == .safi ? 0x0a707a : 0xb9264a }
    var coat: Int { self == .safi ? 0xffac48 : 0x523944 }
    var hat: Int { self == .safi ? 0xfff4e0 : 0xf94149 }
}

typealias TilePoint = SIMD2<Float>

struct Platter: Equatable, Sendable {
    var food: Parcel
    var hands: UInt8 = 0
    var linked: Bool { hands == 3 }
    mutating func prepared(by chef:Int) { hands |= UInt8(1)<<chef }
}

struct Countertop: Sendable {
    let tile: Int
    var kind: Worktop
    var item: Platter?
    var remaining = 0
    var waiting = 0
    var spring = 0
    var machine: Machine? {
        if case .tool(let unit) = kind { return unit }
        return nil
    }
    var ready: Bool { item != nil && remaining <= 0 }
    var burnt: Bool { item?.food == .burnt }
    var fraction: Float {
        guard let machine, item != nil else { return 0 }
        return 1-Float(remaining)/Float(machine.ticks)
    }
    var hot: Bool { machine?.hot == true && ready && !burnt }
    var busy: Bool { machine != nil && item != nil && remaining > 0 }
}

enum KitchenStep: Equatable, Sendable {
    case walk(Int)
    case use(Int)
    var position: Int {
        switch self { case .walk(let cell), .use(let cell):cell }
    }
    var station: Int? {
        if case .use(let tile) = self { return tile }
        return nil
    }
}

struct LineCook: Sendable {
    let role: PastryChef
    var spot: TilePoint
    var look: TilePoint = TilePoint(0,1)
    var stick = TilePoint.zero
    var task: KitchenStep?
    var line: [Int] = []
    var waypoints: [TilePoint] = []
    var tending: Int?
    var hand: Platter?
    var walkCycle: Float = 0
    var speed: Float = 0
    var facing: Float = 0
    var dash = 0
    var cooldown = 0
    var grab = 0
    var toss = 0
    var cheer = 0
    var wet = 0
    var replan = 0
    var bump: Float = 0
    var focus: Int? { task?.station ?? tending }
    var occupied: Bool { task != nil || tending != nil || !line.isEmpty || stick != .zero }
    var index: Int { role.rawValue }

    mutating func stop() {
        task = nil
        waypoints.removeAll(keepingCapacity:true)
        line.removeAll(keepingCapacity:true)
        stick = .zero
        tending = nil
        replan = 0
        dash = 0
    }

    mutating func aim(_ direction: TilePoint) {
        if simd_length_squared(direction)>0.00001 { look = simd_normalize(direction) }
    }

    mutating func take(_ tray:Platter) {
        var marked=tray
        marked.prepared(by:index)
        hand=marked
        grab=12
    }

    mutating func stepAnimation(_ speed: Float) {
        self.speed += (speed - self.speed) * 0.34
        if self.speed < 0.002 { self.speed=0 }
        walkCycle=(walkCycle+speed*0.356).truncatingRemainder(dividingBy:2 * .pi)
        let target=atan2(look.x,look.y)
        let d=atan2(sin(target-facing),cos(target-facing))
        facing += max(-0.45,min(0.45,d*0.36))
        if abs(facing)>2 * Float.pi { facing=facing.truncatingRemainder(dividingBy:2 * .pi) }
        if cooldown>0 { cooldown-=1 }
        if dash>0 {dash-=1}
        if grab>0 {grab-=1}
        if toss>0 {toss-=1}
        if cheer>0 {cheer-=1}
        if wet>0 {wet-=1}
        bump *= 0.88
    }
}

struct Transfer: Sendable {
    let tray: Platter
    let start: TilePoint
    var end: TilePoint
    let source: Int
    let receiver: Int?
    let dock: Int?
    var left: Int
    let ticks: Int

    var progress: Float { 1-Float(left)/Float(ticks) }
}

struct Ticket: Sendable, Hashable, Identifiable {
    let id: Int
    let dish: Treat
    let total: Int
    var patience: Int
    var fraction: Float { Float(patience)/Float(max(1,total)) }
}

enum ShiftStyle: Int, Sendable, Codable, CaseIterable {
    case rush, practice, daily
    var title: String {
        switch self {
        case .rush: "Rush"
        case .practice: "Practice"
        case .daily: "Daily rush"
        }
    }
}

enum KitchenEvent: Sendable, Equatable {
    case ticket(Int)
    case collect(Int,Parcel)
    case put(Int)
    case cook(Int)
    case tap(Int)
    case ready(Int)
    case missed(Treat)
    case scorch(Int)
    case smoke(Int)
    case turn
    case alert(String)
    case delivered(Int,Treat,Int,Bool)
    case handoff(Int)
    case receive(Int)
    case dashing(Int)
    case hurry
    case end
}

enum Command: Equatable, Sendable {
    case station(Int)
    case floor(Int)
    case dash
    case use
    case pass
    case stick(TilePoint)
    case cancel
}

