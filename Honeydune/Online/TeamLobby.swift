import Foundation
import Observation

/// One game-wide listener for invitations, even when a solo shift is open.
/// The player explicitly accepts from Online. No invite replaces a live shift.
@MainActor @Observable final class TeamLobby {
    enum State:Equatable {
        case idle, joining, waiting, matching, paired
        case error(String)
    }
    #if HONEYDUNE_GAME_CENTER
    static let apple=true
    #else
    static let apple=false
    #endif
    #if HONEYDUNE_APP_STORE
    static let testRooms=false
    #else
    static let testRooms=true
    #endif
    static var available:Bool {apple || testRooms}

    private(set) var invited=false
    private(set) var state=State.idle
    private(set) var connectionID:UUID?
    @ObservationIgnored private var dock:GameCenterDock?
    @ObservationIgnored private var connection:(any RushTransport)?
    @ObservationIgnored private var appleSearch=false
    #if !HONEYDUNE_APP_STORE
    @ObservationIgnored private var room:TestRoom?
    #endif

    var busy:Bool {state == .joining || state == .waiting || state == .matching || state == .paired}

    func bootstrap() {
        guard Self.apple,dock==nil else {return}
        let gateway=GameCenterDock()
        dock=gateway
        gateway.note={ [weak self] event in self?.report(event) }
        gateway.bootstrap()
    }

    func find(invite:Bool) {
        guard Self.apple,!busy else {return}
        bootstrap()
        appleSearch=true
        state = .matching
        if invite {dock?.invite()} else {dock?.quickMatch()}
    }

    func respond(accept:Bool) {
        guard invited,!busy else {return}
        invited=false
        if accept {
            appleSearch=true
            state = .matching
            dock?.accept()
        } else {dock?.decline()}
    }

    private func report(_ event:GameCenterNote) {
        switch event {
        case .ready:break
        case .invited:invited=true
        case .invitationEnded:invited=false
        case .searching:if appleSearch {state = .matching}
        case .cancelled:if appleSearch {state = .idle;appleSearch=false}
        case .unavailable(let text):
            if appleSearch {state = .error(text);appleSearch=false}
        case .matched(let pipe):
            guard appleSearch,state == .matching,connection==nil else {pipe.disconnect();return}
            appleSearch=false
            attach(pipe)
        }
    }

    #if !HONEYDUNE_APP_STORE
    func join(_ link:String) {
        guard !busy else {return}
        guard let invitation=TestRoomInvite(link) else {
            state = .error("Paste the full room invitation, including the key at the end.")
            return
        }
        let next=TestRoom()
        room=next
        state = .joining
        next.connect(invitation) { [weak self,weak next] status in
            guard let self,let next,self.room===next else {return}
            switch status {
            case .pending:break
            case .waiting:self.state = .waiting
            case .connected:self.attach(next)
            case .closed:
                self.room=nil
                self.connection=nil
                self.connectionID=nil
                self.state = .error("This room couldn’t connect. It may be offline, full or expired.")
            }
        }
    }
    #endif

    private func attach(_ pipe:any RushTransport) {
        guard connection==nil else {pipe.disconnect();return}
        connection=pipe
        connectionID=UUID()
        state = .paired
    }

    func pull()->(any RushTransport)? {
        guard let pipe=connection else {return nil}
        #if !HONEYDUNE_APP_STORE
        room=nil
        #endif
        connection=nil
        connectionID=nil
        state = .idle
        return pipe
    }

    func cancel() {
        appleSearch=false
        if dock != nil {dock?.cancel()}
        #if !HONEYDUNE_APP_STORE
        let pending=room
        room=nil
        pending?.disconnect()
        #endif
        let pipe=connection
        connection=nil
        connectionID=nil
        pipe?.disconnect()
        state = .idle
    }
}

struct TeamDisplay:Equatable {
    let phase:TeamPhase
    let seat:Int
    let count:Int
    let ready:Bool
    let partnerReady:Bool
    let held:Bool
    let takingBreak:Bool
    let timeout:Int
    let repeatRequested:Bool
    let partnerAgain:Bool
    let canRepeat:Bool
    let left:Bool
    let round:Int
    let signal:Int?
    let canSignal:Bool
    let slow:Bool

    init(_ engine:PairEngine) {
        phase=engine.phase
        seat=engine.seat
        count=Int(ceil(engine.countdown))
        ready=engine.localReady
        partnerReady=engine.peerReady
        held=engine.peerHold
        takingBreak=engine.localHold
        timeout=engine.timeout
        repeatRequested=engine.localAgain
        partnerAgain=engine.peerAgain
        canRepeat=engine.canRepeat
        left=engine.departed
        round=engine.round
        signal=engine.remoteSignal
        canSignal=engine.signalAvailable
        slow=engine.stale
    }

    var name:String {seat==0 ? "Safi":"Inky"}
    var friend:String {seat==1 ? "Safi":"Inky"}
    var image:String {seat==0 ? "friend0":"friend4"}
    var other:String {seat==1 ? "friend0":"friend4"}
    static let signals=["On it!","Need help","Pass here","Thanks!","Nice one!"]
    static let icons=["hand.raised.fill","questionmark.circle.fill","paperplane.fill","heart.fill","star.fill"]
}

/// The same ordered pipe serves a native Game Center match or a private
/// internet test room. The renderer never owns a network connection.
@MainActor final class TeamLink {
    let id=UUID()
    private(set) var engine:PairEngine
    private let pipe:any RushTransport
    private var closed=false
    private var pending: [Data]=[]
    private var dropping=false

    init(pipe:any RushTransport,latest:Int) {
        self.pipe=pipe
        engine=PairEngine(latest:latest)
        pipe.listen { [weak self] event in
            guard let self,!self.closed else {return}
            switch event {
            case .data(let data):
                // A transport may synchronously report a disconnect during
                // send. Keep mutation of the engine on the next frame.
                if self.pending.count<112 && data.count<=KitchenWire.maxSize {
                    self.pending.append(data)
                } else {self.dropping=true}
            case .disconnected:self.dropping=true
            }
        }
        flush()
    }

    func update(_ dt:TimeInterval) {
        guard !closed else {return}
        for bytes in pending {engine.receive(bytes)}
        pending.removeAll(keepingCapacity:true)
        if dropping {engine.connectionClosed()}
        engine.advance(dt)
        flush()
        if engine.departed {
            closed=true
            pipe.disconnect()
        }
    }

    func command(_ key:Command) {engine.command(key);flush()}
    func select(_ id:Int) {engine.chooseTicket(id)}
    func ready() {engine.ready();flush()}
    func signal(_ index:Int) {engine.signal(index);flush()}
    func hold(_ value:Bool) {engine.hold(value);flush()}
    func playAgain() {engine.repeatMatch();flush()}
    func takeEvents()->[KitchenEvent] {engine.takeEvents()}

    private func flush() {
        guard !closed else {return}
        let packets=engine.takePackets()
        for packet in packets {pipe.send(packet.data,reliable:packet.reliable)}
    }

    func close() {
        guard !closed else {return}
        engine.exit()
        flush()
        closed=true
        pipe.disconnect()
        pending.removeAll()
    }
}
