import Foundation
import simd

/// Value-only cooking simulation. Input from touch, a controller, or a replay
/// enters through the same commands. All durations are exact 60 Hz ticks.
struct Shift: Sendable {
    static let rate=60
    static let dashDelay=71
    static let scorchDelay=12*rate
    static let maxLine=4
    static let coast=74
    let kitchen: Kitchen
    let style: ShiftStyle
    let isTeam: Bool
    let seed: Int
    private(set) var orderDeck: [Treat]
    private(set) var randomness: UInt64
    private(set) var counter=0
    var chefs: [LineCook]
    var tables: [Countertop?]
    let stationCells:[Int]
    private(set) var queue: [Ticket] = []
    var parcel: Transfer?
    var ticks = 0
    var elapsed = 0
    var issuing = 0
    var completed = 0
    var streak = 0
    var bestStreak = 0
    var handoffs = 0
    var links = 0
    var misses = 0
    var spoiled = 0
    var points = 0
    var ended = false
    var chosen = 0
    var selectedTicket: Int?
    var intro: Bool
    var events: [KitchenEvent] = []
    var help: String?
    var helpTicks = 0
    var lastDelivery: (food:Treat, points:Int, linked:Bool, tick:Int)?
    var chainTimer = 0
    private var accumulator: Double = 0
    private var parity = 0
    var timed: Bool { style != .practice }
    var runningClock: Bool { timed && !intro }
    var remaining: Int { max(0,kitchen.seconds * Self.rate - elapsed) }
    var seconds: Int { (remaining+Self.rate-1)/Self.rate }
    var stars: Int { kitchen.stars(for:completed) }
    var medal: Int { timed ? stars:0 }
    var earnings: Int { timed ? min(420,completed*4+links*3+min(90,points/120)+15*stars):0 }
    var selected: LineCook { chefs[chosen] }
    var activeOrder:Ticket? { queue.first { $0.id == selectedTicket } ?? queue.first }
    var orderSlots: Int { kitchen.id == 1 ? 1 : (kitchen.id == 2 ? 2:3) }
    var flightInProgress: Bool { parcel?.dock != nil }
    var beltPeriod: Int { kitchen.rotation }
    var changingIn: Int { beltPeriod>0 ? beltPeriod-(elapsed%beltPeriod):0 }
    var warnings: Bool { changingIn > 0 && changingIn<=2*Self.rate }
    var plume: Float? {
        guard kitchen.mist>0, elapsed>=kitchen.mist else { return nil }
        let progress=Float(elapsed%kitchen.mist)/Float(224)
        guard progress<1 else { return nil }
        return (progress*10.0-5.0) * ((elapsed/kitchen.mist)%2==1 ? 1:-1)
    }
    var aboutToSteam: Bool { kitchen.mist>0 && kitchen.mist-(elapsed%max(1,kitchen.mist))<96 }

    init(kitchen:Kitchen, style:ShiftStyle = .rush, seed:Int = 0, tutorial:Bool = false, team:Bool = false) {
        self.kitchen=kitchen
        self.isTeam=team
        self.style=style
        self.seed=seed
        self.intro=tutorial && kitchen.id==1 && style == .rush
        randomness=UInt64(truncatingIfNeeded:seed) &+ 0x545200f20de76
        orderDeck=Array(kitchen.menu.reversed())
        chefs = PastryChef.allCases.map { role in
            let spawn=FloorPlan.center(kitchen.start[role.rawValue])
            return LineCook(role:role,spot:spawn)
        }
        tables=kitchen.tools.enumerated().map { index, kind in
            kind.map { Countertop(tile:index,kind:$0) }
        }
        stationCells=kitchen.tools.indices.filter {kitchen.tools[$0] != nil}
        if style == .daily { shuffleMenu() }
        requestOrder()
        if team {requestOrder()}
    }

    private mutating func shuffleMenu() {
        orderDeck = kitchen.menu
        guard orderDeck.count>1 else { return }
        for i in stride(from:orderDeck.count-1,through:1,by:-1) {
            randomness=randomness &* 6364136223846793005 &+ 1442695040888963407
            let j=Int((randomness >> 29) % UInt64(i+1))
            orderDeck.swapAt(i,j)
        }
        if orderDeck.last == queue.last?.dish || orderDeck.last == lastDelivery?.food {
            orderDeck.swapAt(0,orderDeck.count-1)
        }
    }

    private mutating func requestOrder() {
        guard queue.count < orderSlots else { return }
        if orderDeck.isEmpty { shuffleMenu() }
        guard let dish=orderDeck.popLast() else { return }
        let base = kitchen.id<4 ? 46 : (kitchen.id<15 ? 38:33)
        let seconds = base+(dish.method.count-2)*6+(kitchen.bridge ? 12:0)
        let life = seconds*Self.rate
        counter+=1
        queue.append(Ticket(id:counter,dish:dish,total:life,patience:life))
        issuing = (kitchen.id<=2 ? 9 : 7)*Self.rate
        if counter>1 { emit(.ticket(counter)) }
    }

    mutating func choose(_ chef:Int) {
        guard !ended, chefs.indices.contains(chef), chef != chosen else { return }
        chefs[chosen].stick = .zero
        chosen=chef
        help=nil
        helpTicks=0
    }

    mutating func select(_ ticket:Int) {
        if queue.contains(where:{$0.id==ticket}) {
            selectedTicket = selectedTicket==ticket ? nil:ticket
        }
    }

    mutating func emit(_ event:KitchenEvent) {
        if events.count<96 { events.append(event) }
    }
    mutating func takeEvents()->[KitchenEvent] {
        let copy=events
        events.removeAll(keepingCapacity:true)
        return copy
    }

    mutating func notify(_ id:Int, _ hint:String) {
        // Each player has their own guidance, including local VoiceOver.
        guard !isTeam || chosen==id else {return}
        notify(hint)
    }

    mutating func notify(_ hint:String) {
        if help != hint || helpTicks<45 { emit(.alert(hint)) }
        help=hint
        helpTicks=122
    }

    /// Feed elapsed frame time. The presentation layer discards time spent
    /// asleep. Here a one-second upper bound protects against a bad replay.
    mutating func advance(_ interval:TimeInterval) {
        guard !ended, interval.isFinite, interval>0 else { return }
        accumulator += min(1,interval)*Double(Self.rate)
        let whole=Int((accumulator + 1e-8).rounded(.down))
        accumulator=max(0,accumulator-Double(whole))
        for _ in 0..<whole where !ended { step() }
    }

    mutating func step() {
        guard !ended else { return }
        ticks+=1
        if !intro { elapsed+=1 }
        if helpTicks>0 {
            helpTicks-=1
            if helpTicks==0 { help=nil }
        }
        if chainTimer>0 {
            chainTimer-=1
            if chainTimer==0 { streak=0 }
        }
        if !intro {
            if beltPeriod>0 && elapsed%beltPeriod==0 { rotateCrates() }
            if kitchen.mist>0 && elapsed%kitchen.mist==0 { emit(.turn) }
        }
        parity=1-parity
        for id in [parity,1-parity] { moveChef(id) }
        resolveCrowding()
        moveTransfer()
        updateTables()

        if !intro {
            if timed {
                for i in queue.indices.reversed() {
                    queue[i].patience-=1
                    if queue[i].patience<=0 {
                        let expired=queue.remove(at:i)
                        if selectedTicket == expired.id { selectedTicket=nil }
                        misses+=1
                        streak=0
                        chainTimer=0
                        emit(.missed(expired.dish))
                    }
                }
                if remaining == 10*Self.rate { emit(.hurry) }
                if remaining <= 0 {
                    ended=true
                    emit(.end)
                    return
                }
            }
            issuing-=1
            if queue.isEmpty || (queue.count<orderSlots && issuing<=0) { requestOrder() }
        }
    }

    mutating func finishPractice() {
        guard !ended, !timed else {return}
        ended=true
        emit(.end)
    }

    mutating func serve(_ id:Int, at cell:Int) {
        guard let tray=chefs[id].hand else {
            notify(id, "Bring a finished order to the bell.")
            return
        }
        guard let dish=tray.food.finished else {
            if tray.food == .burnt { notify(id, "Take the burnt batch to compost.") }
            else { notify(id, "Finish the recipe first.") }
            return
        }
        guard let slot=queue.firstIndex(where:{$0.dish==dish}) else {
            notify(id, "No order for that yet. Save it on a counter.")
            return
        }
        let order=queue.remove(at:slot)
        if selectedTicket==order.id { selectedTicket=nil }
        completed+=1
        streak+=1
        if tray.linked { links+=1 }
        chainTimer = (kitchen.bridge ? 24:19)*Self.rate
        bestStreak=max(bestStreak,streak)
        let pay = 80 + 10*dish.method.count + 10*min(5,streak-1) + (tray.linked ? 30:0) + Int(25*order.fraction)
        points+=pay
        chefs[id].hand=nil
        chefs[id].cheer=25
        tables[cell]?.spring=27
        lastDelivery=(dish,pay,tray.linked,ticks)
        if !isTeam || id==chosen {
            help=nil
            helpTicks=0
        }
        intro=false
        emit(.delivered(id,dish,pay,tray.linked))
        issuing=min(issuing,81)
        if queue.isEmpty { requestOrder() }
    }

    private mutating func rotateCrates() {
        let slots=kitchen.carousel
        guard let last=slots.last, slots.count>1, let tail=tables[last]?.kind else {return}
        for i in stride(from:slots.count-1,through:1,by:-1) {
            if let kind=tables[slots[i-1]]?.kind { tables[slots[i]]?.kind=kind }
        }
        tables[slots[0]]?.kind=tail
        func rotated(_ old:Int)->Int {
            guard let n=slots.firstIndex(of:old) else {return old}
            return slots[(n+1)%slots.count]
        }
        // A moving crate takes the chef's order with it. A queued tap
        // should never turn from lemons into dough halfway across the room.
        for id in chefs.indices {
            let queued=chefs[id].line.map(rotated)
            if let next=chefs[id].task?.station,slots.contains(next) {
                chefs[id].stop()
                _=start(.use(rotated(next)),for:id)
            }
            chefs[id].line=queued
        }
        emit(.turn)
    }
}

