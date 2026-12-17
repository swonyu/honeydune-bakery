import Foundation
import simd

enum TeamPhase:Equatable,Sendable {
    case joining, briefing, countdown, cooking, checking, complete
    case stopped(TeamIssue)
}

enum TeamIssue:Error,Equatable,Sendable {
    case unavailable, left, expired, incompatible, mismatch, interrupted
    var explanation:String {
        switch self {
        case .unavailable: "The room is unavailable. Check your connection or try a new room."
        case .left:"The other chef left the kitchen."
        case .expired:"The kitchen lost its connection. Try a new match."
        case .incompatible:"These games couldn’t connect. Use the same version on both devices."
        case .mismatch:"The two kitchens went out of sync. Your saved progress is safe."
        case .interrupted:"This shift closed after a long pause."
        }
    }
}

struct KitchenPacket:Equatable,Sendable {
    let data:Data
    let reliable:Bool
}

/// The first phone orders events on a fixed 60 Hz timeline. The second phone
/// replays the same small, reliable command log. It predicts its own input and
/// corrects to confirmed ticks. A final checksum must agree before settlement.
/// The protocol never accepts another player's balance, score or character state.
struct PairEngine:Sendable {
    private(set) var phase:TeamPhase = .joining
    private(set) var seat=0
    private(set) var round=1
    private(set) var live:Shift
    private(set) var localReady=false
    private(set) var peerReady=false
    private(set) var localHold=false
    private(set) var peerHold=false
    private(set) var localAgain=false
    private(set) var peerAgain=false
    private(set) var departed=false
    private(set) var remoteSignal:Int?
    private(set) var countdown=3.0
    private(set) var rtt:Double=0
    private(set) var lastCorrection:Float=0
    private(set) var peakCorrection:Float=0
    private(set) var received=0
    private(set) var sent=0
    private(set) var corrections=0

    private let nonce:UInt64
    private let bestKitchen:Int
    private var other:UInt64?
    private var baseLevel=2
    private var baseSeed=0
    private var identified=false
    private var serial=0
    private var seen=[0,0]
    private var confirmed:Shift
    private var sentKeys:[TimedInput]=[]
    private var events:[KitchenEvent]=[]
    private var outbox:[KitchenPacket]=[]
    private var elapsed=0.0
    private var stageTime=0.0
    private var hunger=0.0
    private var lastHello = -2.0
    private var lastMark=0
    private var sinceTruth=0.0
    private var peerSpan=0.0
    private var buffer=0.0
    private var holdTime=0.0
    private var markTime=0.0
    private var pingID:UInt32=0
    private var lastPing = -2.0
    private var lastSignal = -2.0
    private var shownSignal = -5.0
    private var holdBudget=16.0
    private var budget=120.0
    private var localBudget=48.0
    private var frequency=0.0
    private var keyWindow=0
    private var nextStick:CookInput?
    private var previousStick:CookInput?
    private var stickTime = -1.0
    private var ticket:Int?
    private var drift=[TilePoint.zero,TilePoint.zero]

    var host:Bool {seat==0}
    var paused:Bool {localHold || peerHold}
    var timeout:Int {max(0,Int(ceil(30-holdTime)))}
    var canRepeat:Bool {phase == .complete && !departed && round<12}
    var stableTick:Int {host ? live.ticks:confirmed.ticks}
    var stableDigest:UInt32 {host ? live.fingerprint:confirmed.fingerprint}
    var stale:Bool {hunger>2.0 || (!host && sinceTruth>0.75 && phase == .cooking && !paused)}
    var signalAvailable:Bool {elapsed-lastSignal>=0.9}
    var waitingForAcknowledgement:Bool {phase == .checking}
    var display:Shift {
        guard !host,phase == .cooking else {return live}
        var view=live
        for i in 0..<2 where simd_length_squared(drift[i])>0.00001 {
            let from=view.chefs[i].spot
            let to=from+drift[i]
            if view.kitchen.floor.visible(from,to) {view.chefs[i].spot=to}
        }
        return view
    }

    init(latest:Int,nonce:UInt64 = UInt64.random(in:1...UInt64.max)) {
        self.nonce=max(1,nonce)
        bestKitchen=min(30,max(1,latest))
        let initial=Shift(kitchen:ServiceBook.kitchen(2),team:true)
        live=initial
        confirmed=initial
        greet()
    }

    mutating func takePackets()->[KitchenPacket] {
        let items=outbox
        outbox.removeAll(keepingCapacity:true)
        return items
    }

    mutating func takeEvents()->[KitchenEvent] {
        let items=events
        events.removeAll(keepingCapacity:true)
        return items
    }

    private mutating func write(_ message:KitchenWire) {
        guard !departed else {return}
        let bytes=message.encode(round:round)
        if outbox.count>=120 {stop(.expired);return}
        sent+=bytes.count
        outbox.append(KitchenPacket(data:bytes,reliable:message.priority))
    }

    private mutating func collect(_ stream:[KitchenEvent]) {
        let capacity=max(0,96-events.count)
        events.append(contentsOf:stream.prefix(capacity))
    }

    private mutating func greet() {
        lastHello=elapsed
        write(.hello(nonce,bestKitchen))
    }

    private mutating func stop(_ issue:TeamIssue) {
        departed=true
        if phase != .complete {phase = .stopped(issue)}
        sentKeys.removeAll()
        nextStick=nil
        localHold=false
        peerHold=false
    }

    mutating func connectionClosed() {
        guard !departed else {return}
        stop(.left)
    }

    mutating func exit() {
        guard !departed else {return}
        write(.leave)
        stop(.left)
    }

    private mutating func setupRound() {
        let level=2+((baseLevel-2+round-1)%29)
        let k=ServiceBook.kitchen(level)
        live=Shift(kitchen:k,seed:baseSeed + round,team:true)
        live.choose(seat)
        confirmed=live
        _=live.takeEvents()
        _=confirmed.takeEvents()
        phase = .briefing
        stageTime=0
        serial=0
        seen=[0,0]
        ticket=nil
        localReady=false
        peerReady=false
        localAgain=false
        peerAgain=false
        localHold=false
        peerHold=false
        remoteSignal=nil
        lastSignal = -2
        sentKeys.removeAll(keepingCapacity:true)
        events.removeAll(keepingCapacity:true)
        lastMark=0
        markTime=0
        peerSpan=0
        holdTime=0
        buffer=0
        sinceTruth=0
        countdown=3
        previousStick=nil
        nextStick=nil
        drift=[.zero,.zero]
        focus()
    }

    private mutating func hello(_ number:UInt64,latest:Int) {
        guard number != nonce,other==nil || number==other else {stop(.incompatible);return}
        if other == nil {
            other=number
            seat=nonce<number ? 0:1
            baseLevel=max(2,min(latest,bestKitchen))
            baseSeed=Int((nonce ^ number) & 0x3fff_ffff)
            setupRound()
            // Both peers can install their transport listeners at different times.
            // Repeat our hello before any other action sent in response.
            greet()
        }
        write(.agreed)
    }

    mutating func ready() {
        guard phase == .briefing,!localReady,!departed else {return}
        localReady=true
        write(.ready)
        beginIfReady()
    }

    private mutating func beginIfReady() {
        if host,phase == .briefing,peerReady,localReady {
            write(.start)
            startCount()
        }
    }

    private mutating func startCount() {
        phase = .countdown
        countdown=max(2.55,3-(host ? 0:rtt/2))
        stageTime=0
    }

    mutating func repeatMatch() {
        guard canRepeat,!localAgain else {return}
        localAgain=true
        write(.again)
        rematchIfReady()
    }

    private mutating func rematchIfReady() {
        guard canRepeat,localAgain,peerAgain else {return}
        round+=1
        setupRound()
    }

    mutating func chooseTicket(_ id:Int) {
        guard phase == .cooking,!paused,live.queue.contains(where:{$0.id==id}) else {return}
        ticket=id==ticket ? nil:id
        focus()
    }

    private mutating func focus() {
        if let id=ticket,!live.queue.contains(where:{$0.id==id}) {ticket=nil}
        live.selectedTicket=ticket ?? (seat==1 && live.queue.count>1 ? live.queue[1].id:nil)
    }

    mutating func signal(_ value:Int) {
        guard (0..<5).contains(value),phase == .cooking,!paused,signalAvailable else {return}
        lastSignal=elapsed
        write(.signal(value))
    }

    mutating func hold(_ state:Bool) {
        guard !departed,phase == .cooking || phase == .countdown,localHold != state else {return}
        if state && !paused {command(.stick(.zero))}
        localHold=state
        if !paused {holdTime=0;sinceTruth=0;hunger=0}
        write(.hold(state))
        if host,phase == .cooking {mark()}
    }

    mutating func command(_ command:Command) {
        guard phase == .cooking,!departed,!paused,!live.ended,let key=CookInput(command) else {return}
        if key.code==7 {
            nextStick=key
            if key.a != 63 || key.b != 63 {
                guard elapsed-stickTime>=1/24.0 else {return}
            }
            flushStick()
        } else {
            flushStick()
            previousStick=nil
            send(key)
        }
    }

    private mutating func flushStick() {
        guard let key=nextStick else {return}
        nextStick=nil
        if previousStick==key {return}
        if send(key) {
            previousStick=key
            stickTime=elapsed
        } else {
            nextStick=key
        }
    }

    @discardableResult
    private mutating func send(_ key:CookInput) -> Bool {
        // Never consume the last token on an action that might leave the
        // chef moving when the player releases the wheel.
        let releasing=key.code==7 && key.a==63 && key.b==63
        guard localBudget >= (releasing ? 1:2),serial<20_000,phase == .cooking else {return false}
        localBudget-=1
        serial+=1
        let event=TimedInput(tick:live.ticks,cook:seat,serial:serial,key:key)
        if host {
            apply(event)
        } else {
            if sentKeys.count>=96 {stop(.expired);return false}
            sentKeys.append(event)
            _=live.send(key.command,as:seat)
            _=live.takeEvents()
            write(.intent(serial,key))
        }
        return true
    }

    private mutating func apply(_ event:TimedInput) {
        // The kitchen is the only authority on collisions, carry limits and
        // cooldowns. Failed commands are echoed too, so acknowledgement is exact.
        seen[event.cook]=event.serial
        _=live.send(event.key.command,as:event.cook)
        collect(live.takeEvents())
        write(.action(event))
    }

    private mutating func mark() {
        lastMark=live.ticks
        markTime=elapsed
        write(.confirm(live.ticks,live.fingerprint))
    }

    private mutating func authorize(_ index:Int,key:CookInput) {
        guard host,phase == .cooking,!live.ended,index>seen[1] else {return}
        guard index==seen[1]+1,index<=20_000 else {stop(.incompatible);return}
        if elapsed-frequency>=1 {frequency=elapsed;keyWindow=0}
        keyWindow+=1
        guard keyWindow<=94 else {stop(.incompatible);return}
        let event=TimedInput(tick:live.ticks,cook:1,serial:index,key:key)
        apply(event)
    }

    /// An ordered event binds all simulation steps before its tick. Messages
    /// cannot advance the guest past the real length of that kitchen.
    private mutating func reach(_ tick:Int) -> Bool {
        // The guest never enables input from a guessed start time.
        // Only the host’s reliable opening marker unlocks the kitchen.
        if phase == .countdown,tick==0,!host {startCooking()}
        guard phase == .cooking,tick>=confirmed.ticks else {return false}
        guard tick<=confirmed.kitchen.seconds*60,tick-confirmed.ticks<=240,
              Double(tick)<=peerSpan*60+110 else {stop(.mismatch);return false}
        while confirmed.ticks<tick && !confirmed.ended {confirmed.step()}
        guard confirmed.ticks==tick else {stop(.mismatch);return false}
        collect(confirmed.takeEvents())
        sinceTruth=0
        return true
    }

    private mutating func handle(_ action:TimedInput) {
        guard !host,phase == .cooking || phase == .countdown,action.serial>seen[action.cook] else {return}
        guard action.serial==seen[action.cook]+1,action.serial<=20_000 else {stop(.mismatch);return}
        if action.cook==seat {
            guard let expected=sentKeys.first,expected.serial==action.serial,
                  expected.key==action.key else {stop(.mismatch);return}
        }
        guard reach(action.tick),!confirmed.ended else {return}
        if action.cook==seat {sentKeys.removeFirst()}
        seen[action.cook]=action.serial
        _=confirmed.send(action.key.command,as:action.cook)
        collect(confirmed.takeEvents())
        reconcile()
    }

    private mutating func verify(_ tick:Int,_ digest:UInt32) {
        guard !host else {return}
        if phase == .complete,tick==confirmed.ticks,digest==confirmed.fingerprint {
            write(.ack(digest))
            return
        }
        guard reach(tick) else {return}
        guard digest==confirmed.fingerprint else {stop(.mismatch);return}
        if confirmed.ended {
            live=confirmed
            sentKeys.removeAll()
            localHold=false;peerHold=false
            write(.ack(digest))
            phase = .complete
            stageTime=0
        } else {reconcile()}
    }

    private mutating func reconcile() {
        let before=[live.chefs[0].spot,live.chefs[1].spot]
        let aim=confirmed.ticks+Int((min(rtt*0.5,0.15)*60).rounded())
        let target=max(confirmed.ticks,min(confirmed.ticks+25,max(aim,live.ticks)))
        live=confirmed
        var next=0
        while !live.ended {
            while next<sentKeys.count,sentKeys[next].tick<=live.ticks {
                _=live.send(sentKeys[next].key.command,as:seat)
                next+=1
            }
            if live.ticks>=target {break}
            live.step()
        }
        // A client-side effect is heard exactly once, on confirmation.
        _=live.takeEvents()
        focus()
        lastCorrection=simd_distance(before[seat],live.chefs[seat].spot)
        if lastCorrection>0.0001 {corrections+=1}
        peakCorrection=max(peakCorrection,lastCorrection)
        for i in 0..<2 {
            let offset=drift[i]+before[i]-live.chefs[i].spot
            drift[i]=simd_length_squared(offset)<1.5 ? offset:.zero
        }
    }

    private mutating func startCooking() {
        phase = .cooking
        stageTime=0
        peerSpan=0
        sinceTruth=0
        countdown=0
        collect([.ticket(live.queue.first?.id ?? 0)])
        if host {mark()}
    }

    mutating func receive(_ data:Data) {
        guard !departed else {return}
        guard budget>=1,let (epoch,message)=KitchenWire.decode(data) else {stop(.incompatible);return}
        budget-=1
        received+=data.count
        if epoch<round {return}
        // A new round's transient ping can overtake its reliable rematch.
        if epoch>round {if message.priority {stop(.incompatible)};return}
        hunger=0
        switch message {
        case .hello(let number,let level):
            if round==1 {hello(number,latest:level)}
        case .agreed:
            if other != nil {identified=true}
        case .ready:
            if phase == .briefing {peerReady=true;beginIfReady()}
        case .start:
            if !host,phase == .briefing,localReady,peerReady {startCount()}
        case .intent(let index,let key):authorize(index,key:key)
        case .action(let action):handle(action)
        case .confirm(let tick,let digest):verify(tick,digest)
        case .ack(let digest):
            if host,phase == .checking,live.ended {
                guard live.fingerprint==digest else {stop(.mismatch);return}
                phase = .complete
                localHold=false;peerHold=false
                stageTime=0
            }
        case .hold(let value):
            guard phase == .cooking || phase == .countdown else {break}
            if value != peerHold {
                // A reliable channel can deliver a pause and a resume in the
                // same frame after retransmission. Budget bursts, not gaps.
                if value {
                    guard holdBudget>=1 else {stop(.interrupted);return}
                    holdBudget-=1
                    // The partner's pause also removes our control wheel.
                    // Put our own release on the same ordered command log.
                    if !paused {command(.stick(.zero))}
                }
                peerHold=value
                if !paused {sinceTruth=0;holdTime=0}
                if host,phase == .cooking {mark()}
            }
        case .ping(let id):write(.pong(id))
        case .pong(let id):
            if id==pingID {
                let sample=min(0.9,max(0,elapsed-lastPing))
                rtt=rtt==0 ? sample:rtt*0.72+sample*0.28
            }
        case .signal(let value):
            if elapsed-shownSignal>0.6,phase == .cooking {shownSignal=elapsed;remoteSignal=value}
        case .again:
            if canRepeat {peerAgain=true;rematchIfReady()}
        case .leave:stop(.left)
        }
    }

    mutating func advance(_ interval:TimeInterval) {
        guard !departed,interval.isFinite,interval>0 else {return}
        // A phone can suspend the main queue for most of a break. Charge
        // the real time to the lobby and pause deadlines, never to orders.
        let wall=min(310,interval)
        let delta=min(wall,0.25)
        elapsed+=wall
        if !paused {stageTime+=wall}
        hunger+=wall
        budget=min(120,budget+delta*80)
        localBudget=min(48,localBudget+delta*42)
        holdBudget=min(16,holdBudget+delta)
        if elapsed-shownSignal>2.7 {remoteSignal=nil}
        if !identified && round==1 && elapsed-lastHello>0.64 {greet()}
        if elapsed-lastPing>=1 && other != nil {
            lastPing=elapsed
            pingID &+= 1
            write(.ping(pingID))
        }
        if (!paused && hunger>13) || (phase == .joining && stageTime>16) || (phase == .briefing && stageTime>115) {
            stop(.expired);return
        }
        if paused {
            holdTime+=wall
            if holdTime>=30 {stop(.interrupted)}
            return
        }
        switch phase {
        case .joining,.briefing,.stopped:break
        case .countdown:
            countdown=max(0,countdown-delta)
            if host && countdown<=0 {startCooking()}
            if !host && stageTime>14 {stop(.expired)}
        case .cooking:
            if elapsed-stickTime>=1/24.0 {flushStick()}
            peerSpan+=delta
            sinceTruth+=delta
            if !host,sinceTruth>6 {stop(.expired);return}
            buffer+=delta*60
            let count=min(15,Int((buffer+1e-8).rounded(.down)))
            buffer=max(0,buffer-Double(count))
            for _ in 0..<count where !live.ended {
                if !host && live.ticks-confirmed.ticks>=26 {break}
                live.step()
            }
            if host {
                collect(live.takeEvents())
                if live.ended {
                    phase = .checking;stageTime=0;mark()
                } else if live.ticks-lastMark>=12 {mark()}
            } else {
                _=live.takeEvents()
                let decay=Float(exp(-delta/0.094))
                for i in 0..<2 {drift[i] *= decay}
            }
            focus()
        case .checking:
            if elapsed-markTime>0.75 {mark()}
            if stageTime>10 {stop(.expired)}
        case .complete:
            if stageTime>150 {exit()}
        }
    }
}
