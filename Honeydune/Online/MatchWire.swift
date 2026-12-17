import Foundation
import simd

/// Only gameplay intent crosses the connection. Neither player may supply
/// positions, inventory, stars, scores, prices, save data or ad entitlements.
struct CookInput:Equatable,Sendable {
    let code:UInt8
    let a:UInt8
    let b:UInt8

    init?(_ command:Command) {
        switch command {
        case .station(let cell),.floor(let cell):
            guard (0..<63).contains(cell) else {return nil}
            if case .station=command {code=1} else {code=2}
            a=UInt8(cell); b=0
        case .use: code=3;a=0;b=0
        case .pass: code=4;a=0;b=0
        case .dash: code=5;a=0;b=0
        case .cancel: code=6;a=0;b=0
        case .stick(let point):
            guard point.x.isFinite, point.y.isFinite else {return nil}
            func axis(_ f:Float)->UInt8 {UInt8(Int((max(-1,min(1,f))*63).rounded())+63)}
            code=7;a=axis(point.x);b=axis(point.y)
        }
    }
    init?(_ kind:UInt8,_ a:UInt8,_ b:UInt8) {
        switch kind {
        case 1,2: guard a<63,b==0 else {return nil}
        case 3...6: guard a==0,b==0 else {return nil}
        case 7:guard a<=126,b<=126 else {return nil}
        default:return nil
        }
        code=kind; self.a=a; self.b=b
    }
    var command:Command {
        switch code {
        case 1: .station(Int(a))
        case 2: .floor(Int(a))
        case 3: .use
        case 4: .pass
        case 5: .dash
        case 7: .stick(TilePoint((Float(a)-63)/63,(Float(b)-63)/63))
        default: .cancel
        }
    }
}

struct TimedInput:Equatable,Sendable {
    let tick:Int
    let cook:Int
    let serial:Int
    let key:CookInput
}

/// One versioned, bounded record per packet. All integers are little endian.
/// Fixed fields make an invalid shape cheap to reject before any simulation.
enum KitchenWire:Equatable,Sendable {
    static let version:UInt8=1
    static let maxSize=64
    case hello(UInt64,Int)
    case agreed
    case ready
    case start
    case intent(Int,CookInput)
    case action(TimedInput)
    case confirm(Int,UInt32)
    case ack(UInt32)
    case hold(Bool)
    case ping(UInt32)
    case pong(UInt32)
    case signal(Int)
    case again
    case leave

    var priority:Bool {
        switch self {
        case .ping,.pong,.signal:false
        default:true
        }
    }

    func encode(round:Int) -> Data {
        var bytes:[UInt8]=[0x48,0x52,Self.version,UInt8(clamping:round)]
        func u16(_ value:Int) {
            bytes.append(UInt8(truncatingIfNeeded:value))
            bytes.append(UInt8(truncatingIfNeeded:value>>8))
        }
        func u32(_ value:UInt32) {
            u16(Int(value));u16(Int(value>>16))
        }
        func input(_ key:CookInput) {bytes += [key.code,key.a,key.b]}
        switch self {
        case .hello(let nonce,let level):
            bytes.append(1)
            u32(UInt32(truncatingIfNeeded:nonce))
            u32(UInt32(truncatingIfNeeded:nonce>>32))
            bytes.append(UInt8(clamping:level))
        case .agreed:bytes.append(2)
        case .ready:bytes.append(3)
        case .start:bytes.append(4)
        case .intent(let serial,let key):
            bytes.append(5);u16(serial);input(key)
        case .action(let action):
            bytes.append(6);u16(action.tick);bytes.append(UInt8(clamping:action.cook))
            u16(action.serial);input(action.key)
        case .confirm(let tick,let digest):
            bytes.append(7);u16(tick);u32(digest)
        case .ack(let digest):
            bytes.append(8);u32(digest)
        case .hold(let value):bytes += [9,value ? 1:0]
        case .ping(let id):bytes.append(10);u32(id)
        case .pong(let id):bytes.append(11);u32(id)
        case .signal(let value):bytes += [12,UInt8(clamping:value)]
        case .again:bytes.append(13)
        case .leave:bytes.append(14)
        }
        return Data(bytes)
    }

    static func decode(_ data:Data) -> (Int,KitchenWire)? {
        guard (5...maxSize).contains(data.count) else {return nil}
        let raw=[UInt8](data)
        guard raw[0]==0x48,raw[1]==0x52,raw[2]==version,raw[3]>0,raw[3]<=12 else {return nil}
        let round=Int(raw[3])
        func u16(_ i:Int)->Int {Int(raw[i]) | (Int(raw[i+1])<<8)}
        func u32(_ i:Int)->UInt32 {UInt32(u16(i)) | (UInt32(u16(i+2))<<16)}
        func input(_ i:Int)->CookInput? { CookInput(raw[i],raw[i+1],raw[i+2]) }
        let message:KitchenWire
        switch (raw[4],raw.count) {
        case (1,14):
            let nonce=UInt64(u32(5)) | (UInt64(u32(9))<<32)
            guard nonce>0,(1...30).contains(raw[13]) else {return nil}
            message = .hello(nonce,Int(raw[13]))
        case (2,5):message = .agreed
        case (3,5):message = .ready
        case (4,5):message = .start
        case (5,10):
            guard u16(5)>0,let key=input(7) else {return nil}
            message = .intent(u16(5),key)
        case (6,13):
            guard u16(5)<=18_000,raw[7]<2,u16(8)>0,let key=input(10) else {return nil}
            message = .action(.init(tick:u16(5),cook:Int(raw[7]),serial:u16(8),key:key))
        case (7,11):
            guard u16(5)<=18_000 else {return nil}
            message = .confirm(u16(5),u32(7))
        case (8,9):message = .ack(u32(5))
        case (9,6):
            guard raw[5]<=1 else {return nil}
            message = .hold(raw[5]==1)
        case (10,9):message = .ping(u32(5))
        case (11,9):message = .pong(u32(5))
        case (12,6):
            guard raw[5]<5 else {return nil}
            message = .signal(Int(raw[5]))
        case (13,5):message = .again
        case (14,5):message = .leave
        default:return nil
        }
        return (round,message)
    }
}

/// A stable simulation digest, independent of Swift's randomized hash seed,
/// cosmetics and each player's selected ticket. It detects divergence only.
extension Shift {
    var fingerprint:UInt32 {
        var hash:UInt32 = 2166136261
        func mix(_ number:Int) {
            hash = (hash ^ UInt32(truncatingIfNeeded:number)) &* 16777619
        }
        func tray(_ tray:Platter?) {
            guard let tray else {mix(0);return}
            switch tray.food {
            case .raw(let i):mix(i.rawValue+10)
            case .filling(let t):mix(t.id+20)
            case .prepared(let t):mix(t.id+30)
            case .plate(let t):mix(t.id+40)
            case .burnt:mix(51)
            }
            mix(Int(tray.hands))
        }
        func point(_ p:TilePoint) {
            mix(Int((p.x*256).rounded()));mix(Int((p.y*256).rounded()))
        }
        mix(kitchen.id);mix(seed);mix(ticks);mix(elapsed);mix(ended ? 1:0)
        mix(completed);mix(points);mix(streak);mix(bestStreak);mix(links);mix(spoiled)
        mix(handoffs);mix(issuing);mix(chainTimer);mix(misses);mix(counter)
        mix(Int(truncatingIfNeeded:randomness));mix(Int(randomness>>32))
        mix(orderDeck.count);for dish in orderDeck {mix(dish.id)}
        mix(queue.count);for t in queue {mix(t.id);mix(t.dish.id);mix(t.patience)}
        for c in chefs {
            point(c.spot);point(c.look);point(c.stick)
            mix(c.task?.station ?? -1);mix(c.task?.position ?? -1);mix(c.tending ?? -1)
            mix(c.cooldown);mix(c.dash);mix(c.wet);mix(c.replan)
            mix(c.waypoints.count);for step in c.waypoints {point(step)}
            mix(c.line.count);for stop in c.line {mix(stop)}
            tray(c.hand)
        }
        for cell in stationCells {
            if let s=tables[cell] {
                if case .crate(let item)=s.kind {mix(item.rawValue+1)}
                tray(s.item);mix(s.remaining);mix(s.waiting)
            }
        }
        if let courier=parcel {
            tray(courier.tray);mix(courier.left);mix(courier.source)
            mix(courier.receiver ?? -1);mix(courier.dock ?? -1)
            point(courier.start);point(courier.end)
        }
        return hash
    }
}
