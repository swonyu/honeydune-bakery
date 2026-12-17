import Foundation
import simd

/// Each district dresses the stall the player comes home to, as well as
/// the working dock. Everything stays outside the touchable kitchen floor.
struct MarketScene {
    let place:District
    var sunset:Float {
        switch place {
        case .palm:0
        case .rose:0.31
        case .pier:0.06
        case .mountain:0.5
        case .palace:1
        }
    }
    var awning:Int { [0xe84131,0xd53066,0x108fa9,0x555bb0,0x7d3e83][place.id] }
    var lagoon:Int { [0x37c8ce,0x47c3be,0x199fc7,0x8abdd0,0x435798][place.id] }
    var plate:(Treat,Treat) {
        switch place {
        case .palm:(.croissant,.tart)
        case .rose:(.roll,.macaron)
        case .pier:(.tart,.lemonade)
        case .mountain:(.fudge,.bun)
        case .palace:(.cake,.macaron)
        }
    }

    func scenery(_ world:inout Clay,time t:Float) {
        let sea:Float = -0.45
        let drift=sin(t*0.48)
        switch place {
        case .palm:break
        case .rose:
            for s:Float in [-1,1] {
                let wall=Pose(1.52*s,sea,-3.733)
                world.hibiscus(wall.yaw(s*0.37).scaled(1.19),t+s)
                world.hibiscus(wall.move(-s*0.282,0,-0.108).scaled(0.78),t+s)
            }
            for i in 0..<16 {
                let n=Float(i)
                let f=(t*0.15+n*0.618034).truncatingRemainder(dividingBy:1)
                let x=1.96*cos(n*3.71)+0.21*sin(6.28*f)
                let rose=Pose(x,2.89-2.97*f,-2.855)
                world.oval(rose.roll(12.7*f+n),0.04,0.074,0.033,i%2==0 ? 0xf33d68:0xff94a0,.felt)
            }
        case .pier:
            world.beacon(Pose(-0.067,sea,-3.84).scaled(0.897),t)
            world.launch(Pose(1.391+0.23*drift,sea,-4.02).yaw(-0.23).scaled(1.14),time:t,hull:0x195e89)
            for s:Float in [-1,1] {
                world.ringBuoy(Pose(1.631*s,0.102,0.377).yaw(s*0.09).pitch(0.134).scaled(0.498))
            }
        case .mountain:
            for side:Float in [-1,1] {
                let mountain=Pose(side*1.4,sea,-4.251)
                world.bluff(mountain.scaled(1.151))
                world.pine(mountain.move(-side*0.277,0.83,0.211).scaled(0.783))
                world.cloud(mountain.move(-side*0.294+0.151*drift,0.436,0.651))
                world.aerostat(Pose(1.33*side+0.06*drift,1.64+0.117*sin(side*1.29+t*0.64),-3.719)
                    .scaled(side>0 ? 0.667:0.529),color:side>0 ? 0xeb6043:0x1399a3)
            }
        case .palace:
            for i in -10...10 {
                let n=Float(i)
                let pin=Pose(2.04*cos(n*1.733),1.01+1.613*abs(sin(n*3.746)),-7.54)
                world.goldStar(pin.roll(n).scaled(0.055+0.018*sin(n+2*t)),color:0xffef8a,finish:.glow)
            }
            for side:Float in [-1,1] {
                let pole=Pose(1.606*side,sea,-0.672)
                world.round(pole.move(0,0.96,0),0.057,2.074,0x663f54,.wood)
                world.bead(pole.move(0,2.057,0),0.156,0xffcf5a,.brass)
                world.lantern(pole.move(0,1.855,0.085).roll(0.06*drift).scaled(0.631))
            }
        }
    }
}

extension Clay {
    mutating func lantern(_ p:Pose) {
        let ink=0x70344b, gold=0xf3a931
        oval(p,0.441,0.635,0.441,0xffdf77,.glow)
        for sign:Float in [-1,1] {
            let cap=p.move(0,0.291*sign,0)
            round(cap,0.342,0.139,ink)
            hoop(cap.move(0,-0.028*sign,0),0.347,0.048,gold,.brass)
            bead(cap.move(0,0.089*sign,0),0.101,gold,.brass)
            oval(p.move(sign*0.193,0,0),0.067,0.573,0.061,ink,.wood)
        }
        shape(.drop,p.move(0,0.392,0),0.317,0.239,0.317,gold,.brass)
        bead(p.move(0,0.537,0),0.068,gold,.brass)
        goldStar(p.move(0,0,0.201).scaled(0.18),color:0xd2690e,finish:.clay)
    }

    mutating func hibiscus(_ p:Pose,_ clock:Float) {
        let trunk=p.roll(sin(1.26*clock)*0.029)
        stem(trunk,.zero,V3(0,1.23,0),0.135,0x874334,.wood)
        for s:Float in [-1,1] {
            stem(trunk,V3(0,0.502,0),V3(s*0.303,1.083,0),0.076,0x874334,.wood)
            oval(trunk.move(s*0.201,1.074,0),0.743,0.612,0.664,0x39895c,.leaf)
        }
        oval(trunk.move(0,1.321,0),0.681,0.741,0.69,0x54aa53,.leaf)
        for i in 0..<16 {
            let n=Float(i)
            let bud=trunk.move(0,1.19,0).yaw(n*2.399963).pitch(-0.989+1.652*n/16)
            let at=bud.move(0,0,0.431)
            let color=[0xe63667,0xf76382,0xffaca8,0xffd4ae][i%4]
            if i%4==0 {
                rose(at.pitch(1.3).scaled(0.531))
            } else {
                bead(at,0.197+0.064*abs(sin(n*1.71)),color,.felt)
                bead(at.move(0.002,0.038,0.083),0.087,0xffd989)
            }
        }
    }

    mutating func beacon(_ p:Pose,_ t:Float) {
        let red=0xe94936
        oval(p,1.076,0.304,0.851,0x987362,.brick)
        for i in 0..<6 {
            let q=p.move(0,Float(i)*0.19+0.228,0)
            let width=0.559-0.026*Float(i)
            shape(.drum,q,width,0.195,width,i%2==1 ? red:0xffedc9,.brick)
            if i==2 || i==4 {
                bead(q.move(0,0,width*0.49),0.122,0x385674)
            }
        }
        let light=p.move(0,1.392,0)
        round(light.move(0,-0.083,0),0.659,0.123,0x17485a,.wood)
        hoop(light,0.638,0.058,0xffb833,.brass)
        round(light.move(0,0.117,0),0.386,0.278,0xffdf6e,.glow)
        shape(.point,light.move(0,0.369,0),0.625,0.307,0.625,red)
        bead(light.move(0,0.534,0),0.119,0xffcc47,.brass)
        for i in 0..<4 {
            let post=light.yaw(Float(i)*1.571+t*0.58).move(0,0.117,0.191)
            round(post,0.033,0.282,0x155d6b)
        }
    }

    mutating func ringBuoy(_ p:Pose) {
        let q=p.pitch(1.571)
        hoop(q,0.88,0.189,0xffefd3,.felt)
        for n in 0..<4 {
            let at=q.yaw(1.571*Float(n)+0.786).move(0,0,0.44)
            block(at,0.233,0.193,0.21,0.067,0xf44922,.felt)
        }
    }

    mutating func pine(_ p:Pose) {
        round(p.move(0,0.215,0),0.161,0.481,0x763e26,.wood)
        for i in 0..<3 {
            let n=Float(i),radius=0.901-n*0.181
            let tip=p.move(0,0.551+n*0.296,0)
            shape(.point,tip,radius,0.738,radius,[0x116957,0x198862,0x55ac62][i],.leaf)
        }
    }

    mutating func bluff(_ p:Pose) {
        for i in 0...2 {
            let n=Float(i)
            let edge=p.move(0.329*cos(n*2.492),0.26,-0.139*n).yaw(n*0.644)
            let h=0.562+n*0.349
            block(edge,0.877,h,0.849,0.179,0xaf6963,.brick)
            block(edge.move(0,h/2,0),0.92,0.146,0.887,0.071,0x7ebd6b,.leaf)
        }
    }

    mutating func aerostat(_ p:Pose,color:Int) {
        let bag=p.move(0,0.858,0)
        oval(bag,0.739,0.892,0.739,color,.felt)
        for i in 0..<8 {
            let gore=bag.yaw(Float(i)*0.785)
            oval(gore.move(0,0,0.226),0.302,0.761,0.306,i%2==0 ? 0xffe093:color,.felt)
        }
        for s:Float in [-1,1] {
            stem(p,V3(0.097*s,0.236,0),V3(0.196*s,0.576,0),0.025,0x593028)
        }
        shape(.drum,p.move(0,0.14,0),0.308,0.236,0.303,0xad5b27,.wood)
        hoop(p.move(0,0.24,0),0.315,0.052,0xffad20,.brass)
    }
}

extension Clay {
    mutating func districtLife(_ k:Kitchen,colors:StallPaint,t:Float) {
        for s:Float in [-1,1] {
            let far=Pose(3.61*s,-0.516,-6.191)
            let tide=sin(0.493*t+s)
            let boat=Pose(s*2.71,-0.781,6.566+0.456*tide)
            switch k.district {
            case .palm:
                palm(far.roll(s*0.195).scaled(1.734),breeze:t+s,lush:false)
                launch(boat.yaw(-s*0.46).scaled(1.52),time:t+s,hull:colors.flag)
            case .rose:
                hibiscus(far.move(-0.17*s,0,0.23).scaled(1.808),t+s)
                let pad=boat.yaw(0.24*tide)
                for j in 0...2 {
                    let v=Float(j)
                    let leaf=pad.move(-0.563*v*s,0.063,0.39*cos(v*3.49))
                    oval(leaf,0.946-0.131*v,0.104,0.81-0.083*v,0x3da566,.leaf)
                    rose(leaf.scaled(0.991-v*0.157))
                }
            case .pier:
                if s<0 { beacon(far.move(0.237,0,0.083).scaled(1.713),t) }
                else { palm(far.roll(0.266).scaled(1.536),breeze:t,lush:false) }
                launch(boat.yaw(-s*0.747).scaled(1.864),time:t+s,hull:colors.flag)
                ringBuoy(boat.move(-s*0.606,0.021,0.708).pitch(-1.571).scaled(0.609))
            case .mountain:
                bluff(far.move(0,0,-0.236).scaled(1.668))
                pine(far.move(-s*0.379,1.009,0).scaled(1.411))
                cloud(boat.move(-0.148*s,0.384,0.636).yaw(-s*0.366).scaled(1.212))
                aerostat(boat.pitch(-0.387).scaled(1.323),color:s>0 ? 0xe65d41:0x189991)
            case .palace:
                palm(far.move(0,0,-0.884).roll(s*0.248).scaled(1.608),breeze:t+s,lush:false)
                let royal=far.move(-s*0.73,1.153,0.425)
                lantern(royal.pitch(-0.676).roll(0.07*tide).scaled(1.419))
                for j in 0..<3 {
                    let v=Float(j)
                    let p=boat.move(s*(v-1)*0.745,0.108,0.69*cos(v*3.77+s)+0.1*sin(v+t*0.813))
                    round(p,0.556,0.115,0xce7c34,.wood)
                    let light=p.move(0,0.243,0)
                    oval(light,0.396,0.472,0.396,0xffbf4c,.glow)
                    hoop(light.move(0,0.178,0),0.311,0.053,0xff632c)
                }
            }
        }
    }
}
