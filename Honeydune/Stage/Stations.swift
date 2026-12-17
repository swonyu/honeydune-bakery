import Foundation
import simd

extension Clay {
    mutating func workbench(_ p:Pose, kind:Worktop, color:Int) {
        let wood=0xa44a2d
        let edge=0x69352c
        let enamel: Int
        let top:Int
        switch kind {
        case .counter: enamel=0xc06937;top=0xffbf68
        case .crate: enamel=wood;top=0xf29e49
        case .bell: enamel=0x148b83;top=0x2bae9d
        case .skyTray: enamel=0x1774ac;top=0x288ec0
        case .compost: enamel=0x30774d;top=0x72bd62
        case .tool: enamel=color; top=0xffdd93
        }
        block(p.move(0,0.084,0),0.868,0.177,0.874,0.045,edge,.wood)
        block(p.move(0,0.268,0),0.901,0.312,0.907,0.067,enamel)
        block(p.move(0,0.405,0),0.973,0.094,0.966,0.039,0x8c3d27,.wood)
        block(p.move(0,0.481,0),0.989,0.137,0.992,0.057,top,.wood)
        if kind == .counter {
            for n in -1...1 {
                let board=p.move(Float(n)*0.293,0.556,0)
                block(board,0.286,0.04,0.898,0.018,0xfab761,.wood)
            }
            block(p.move(0,0.271,0.443),0.587,0.193,0.08,0.035,0xdf844a,.wood)
            block(p.move(0,0.286,0.498),0.234,0.057,0.051,0.025,0xffc046,.brass)
        } else if kind == .bell {
            for i in -2...2 {
                let mark=p.move(Float(i)*0.183,0.294,0.448)
                let tint=i%2==0 ? 0xeb4623:0xffedb5
                block(mark,0.184,0.231,0.109,0.032,tint)
                oval(mark.move(0,-0.105,0),0.184,0.167,0.108,tint)
            }
        } else {
            block(p.move(0,0.267,0.441),0.62,0.147,0.039,0.017,edge,.wood)
            block(p.move(0,0.283,0.465),0.274,0.048,0.057,0.023,0xed8e35,.brass)
        }
    }

    mutating func station(_ stand:Countertop, at p:Pose, time t:Float, hot:Bool, gentle:Bool, cable:Bool) {
        let pulse=Float(stand.spring)
        let hop = gentle ? 0:max(0,sin(pulse*0.168))*0.066
        let surface=p.move(0,0.556+hop,0)
        let busy=stand.busy
        let w=gentle ? 0:t
        let dough=0xffd67c, bone=0xffeed4, gold=0xffac32, dark=0x47232b
        let dye:Int=stand.machine?.color ?? 0x349b9b
        switch stand.kind {
        case .counter:break
        case .bell:
            let twist:Float=gentle ? 0:(pulse/27)*sin(0.72*pulse)
            hoop(surface.move(0,0.013,0),0.86,0.047,dough,.brass)
            brassBell(surface.move(0,0.02,0),ring:twist)
        case .crate(let item):
            crate(item,surface)
        case .compost:
            shape(.drum,surface.move(0,0.187,0),0.602,0.362,0.607,0x267c63,.sugar)
            hoop(surface.move(0,0.336,0),0.658,0.102,0x146448)
            round(surface.move(0,0.362,0),0.562,0.074,0x46a759)
            let leaf=surface.move(-0.014,0.423,0).yaw(-0.521)
            shape(.almond,leaf.pitch(1.545),0.263,0.452,0.065,0xe5f5b1)
            block(leaf.move(0,0.028,0.047),0.038,0.019,0.377,0.008,0x59a343)
        case .skyTray:
            block(surface.move(0,0.03,0),0.803,0.069,0.812,0.026,0x174682)
            for n in -2...2 {
                let r=surface.move(Float(n)*0.142,0.085,0)
                round(r.pitch(1.571),0.138,0.698,0x5797b7,.brass)
            }
            for side:Float in [-1,1] {
                block(surface.move(0,0.172,side*0.412),0.832,0.132,0.082,0.029,gold,.brass)
            }
            if !cable,stand.item==nil {
                block(surface.move(0,0.167,0),0.684,0.071,0.659,0.035,0xffbe35,.brass)
                let arrow=surface.move(0,0.221,0)
                block(arrow.move(-0.077,0,0),0.392,0.045,0.123,0.019,bone)
                for side: Float in [-1,1] {
                    block(arrow.move(0.139,0,0.093*side).yaw(0.743*side),0.299,0.047,0.112,0.021,bone)
                }
            }
        case .tool(.oven):
            let oven=surface.move(0,0.228,0)
            let stripe=0xc13422
            block(oven,0.886,0.458,0.816,0.111,stripe)
            block(oven.move(0,0.034,-0.056),0.892,0.477,0.728,0.112,dye)
            let face=oven.move(0,0.102,0.276).pitch(-0.754)
            block(face,0.758,0.491,0.223,0.078,gold,.brass)
            block(face.move(0,-0.01,0.075),0.675,0.411,0.146,0.068,dark)
            block(face.move(0,-0.031,0.15),0.585,0.238,0.021,0.009,busy ? 0xff8520:0x8b3830,busy ? .glow:.clay)
            if busy || stand.burnt {
                for i in -1...1 {
                    let dot=Float(i)
                    let heat=0.23+0.065*sin(w*11.326+3.104*dot)
                    shape(.drop,face.move(0.158*dot,-0.069,0.169).roll(-dot*0.28),0.162,heat,0.051,
                          stand.burnt ? 0x201f2d:0xffd12a,.glow)
                }
            } else {
                oval(face.move(0,-0.046,0.184),0.425,0.202,0.085,0xffb13b)
                for i in -1...1 {
                    block(face.move(0.094*Float(i),-0.043,0.232).roll(-0.49),0.038,0.088,0.017,0.008,0xffe7a4)
                }
            }
            block(face.move(0,0.163,0.167),0.487,0.072,0.078,0.032,bone,.sugar)
            for side:Float in [-1,1] {
                round(oven.move(side*0.302,0.283,-0.233),0.158,0.081,dark)
                round(oven.move(side*0.302,0.336,-0.233),0.122,0.061,gold,.brass)
            }
            block(oven.move(0,0.277,-0.243),0.296,0.059,0.129,0.025,dark)
            for n in -1...1 {
                oval(oven.move(Float(n)*0.078,0.308,-0.241),0.052,0.031,0.054,
                     busy ? 0xffb721:0x51d581,.glow)
            }
        case .tool(.board):
            let board=surface.yaw(-0.077)
            block(board.move(0,0.041,0),0.84,0.1,0.722,0.048,0xbd612b,.wood)
            block(board.move(0,0.092,0),0.787,0.056,0.677,0.027,0xec9b4e,.wood)
            let cut=board.move(-0.038,0.127,0.014)
            if let dish=stand.item {
                if busy {
                    let kind:Treat
                    switch dish.food {
                    case .filling(let recipe),.prepared(let recipe):kind=recipe
                    default:kind = .tart
                    }
                    ingredients(kind.prep,cut.scaled(0.603))
                }
            } else {
                block(cut.move(-0.116,0,0.018),0.371,0.021,0.402,0.009,0xffbd62,.wood)
                for i in 0...2 {
                    let angle=Float(i)
                    block(cut.move(-0.209+angle*0.083,0.013,-0.014).yaw(0.224),0.016,0.012,0.224,0.005,0xcd7433)
                }
            }
            // A little wooden pastry wheel rolls over the cutting board.
            let roll=busy ? 0.191*sin(w*12.81):0.165
            let roller=board.move(roll,0.24,-0.024).yaw(-0.398).pitch(1.5708)
            round(roller,0.189,0.441,0xffd58a,.wood)
            round(roller,0.094,0.773,0x963d25,.wood)
            for end:Float in [-1,1] {
                round(roller.move(0,end*0.294,0),0.113,0.152,0xc43d30,.wood)
            }
        case .tool(.press):
            let pulse:Float = busy ? sin(w*28.0)*0.051:0
            let jar=surface.roll(pulse)
            round(jar.move(0,0.108,0),0.639,0.208,dye)
            hoop(jar.move(0,0.149,0),0.652,0.058,0x79d8c5)
            bead(jar.move(0,0.097,0.312),0.107,0xffdf85)
            if !stand.ready {
                shape(.drum,jar.move(0,0.394,0),0.563,0.393,0.56,0xb7f9ea,.sugar)
                let yellow=stand.item?.food == .plate(.lemonade)
                if busy {
                    shape(.drum,jar.move(0,0.347,0),0.545,0.304,0.549,yellow ? 0xffca00:0xfc5968,.sugar)
                } else {
                    berry(jar.move(-0.009,0.237,0.186).pitch(0.34).scaled(0.938))
                }
                hoop(jar.move(0.269,0.409,0).pitch(1.568),0.29,0.089,dye)
                round(jar.move(0,0.586,0),0.606,0.093,dye)
                round(jar.move(0,0.657,0),0.206,0.069,0xffd560)
                hoop(jar.move(0,0.631,0),0.45,0.028,0x94f4de)
            }
        case .tool(.kettle):
            round(surface.move(0,0.073,0),0.762,0.157,dark)
            hoop(surface.move(0,0.162,0),0.749,0.089,busy ? 0xff6614:0xffc067,busy ? .glow:.brass)
            let pot=surface.move(0,0.351,0)
            oval(pot,0.604,0.471,0.605,dye,.sugar)
            hoop(pot.move(0.296,0.086,0).pitch(1.54),0.315,0.092,gold,.brass)
            shape(.drop,pot.move(-0.297,0.144,0).roll(0.675),0.173,0.329,0.171,dye)
            hoop(pot.move(0,0.178,0),0.49,0.053,gold,.brass)
            round(pot.move(0,0.23,0),0.375,0.071,dye)
            bead(pot.move(0,0.295,0),0.151,gold,.brass)
            badge(pot.move(0,0.03,0.291).pitch(-0.401).scaled(1.52))
        case .tool(.mixer):
            let mixer=surface.move(0,0,0.018)
            block(mixer.move(0,0.065,0),0.669,0.142,0.795,0.068,dye)
            block(mixer.move(0,0.332,-0.246),0.377,0.611,0.307,0.128,dye)
            bowl(mixer.move(0,0.128,0.088).scaled(0.893),accent:bone,tint:0xfcb668)
            if !stand.ready {
                block(mixer.move(0,0.562,-0.038),0.467,0.22,0.659,0.101,dye)
                block(mixer.move(0,0.554,0.239),0.439,0.129,0.156,0.053,0xffd273,.brass)
                let stem=mixer.move(0,0.419,0.152).yaw(busy ? w*8:0)
                round(stem,0.072,0.27,0x613235)
                for i in 0..<3 {
                    hoop(stem.move(0,-0.041,0).yaw(Float(i)*1.047).pitch(1.57),0.191,0.026,0xc6d6cd,.brass)
                }
                oval(mixer.move(0,0.672,0.014),0.26,0.062,0.079,0xffd181)
            }
        }

        if let item=stand.item,stand.ready {
            let baseHeight:Float
            switch stand.kind {
            case .counter:baseHeight=0.038
            case .skyTray:baseHeight=0.176
            case .tool(.board):baseHeight=0.288
            case .tool(.press):baseHeight=0.206
            case .tool(.kettle):baseHeight=0.611
            case .tool(.mixer):baseHeight=0.416
            default:baseHeight=0.502
            }
            let hover = stand.machine == nil ? 0:0.04+0.039*cos(3.281*w)
            bundle(item.food,at:surface.move(0,baseHeight+hover,0).scaled(0.869))
        }
        if stand.busy && stand.machine?.hot==true || stand.burnt || (stand.hot && hot) {
            for i in 0..<4 {
                let n=Float(i)
                let f=(w*(stand.burnt ? 0.919:0.671)+n*0.25).truncatingRemainder(dividingBy:1)
                let drift=0.122*sin(n*2.07+w*1.27)
                let size=(stand.burnt ? 0.256:0.136)*(1.1-f)
                let loc=surface.move(drift+n*0.048-0.138,0.533+0.951*f,-0.171-0.237*f)
                bead(loc,size,stand.burnt ? 0x674d5c:0xfffbed,.mist)
            }
        }
    }
}

