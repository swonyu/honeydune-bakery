import Foundation
import simd

extension Clay {
    mutating func berry(_ p: Pose, foliage: Bool = true) {
        shape(.bud,p.move(0,0.134,0),0.269,0.298,0.261,0xef183a,.sugar)
        if p.scale > 0.67 {
            for layer in 0..<2 {
                for i in 0..<5 {
                    let tilt = p.yaw(Float(i)*1.2566+Float(layer)*0.665)
                    oval(tilt.move(0,0.103+Float(layer)*0.073,layer==0 ? 0.107:0.124)
                        .pitch(layer==0 ? 0.46:0.12),0.016,0.034,0.018,0xffcd77)
                }
            }
        }
        if foliage {
            leaves(p.move(0,0.281,0), count:5, length:0.142)
            oval(p.move(0,0.296,0).pitch(0.41),0.032,0.066,0.029,0x42843c,.leaf)
        }
    }

    mutating func leaves(_ p: Pose, count: Int = 3, length: Float = 0.2) {
        for i in 0..<count {
            let at = p.yaw(Float(i)*2.0 * .pi / Float(count))
            let leaf = at.move(0,length*0.12,length*0.39).pitch(1.31)
            shape(.almond,leaf,length*0.56,length*1.16,length*0.209,i%2==0 ? 0x7eb82b : 0x469928,.leaf)
        }
    }

    mutating func rose(_ p: Pose) {
        leaves(p.move(0,0.035,0),length:0.206)
        for i in 0..<6 {
            let petal = p.yaw(Float(i)*1.0472)
            oval(petal.move(0,0.096,0.081).pitch(0.37),0.161,0.188,0.092,0xf02357,.felt)
        }
        for i in 0..<3 {
            let curl = p.yaw(Float(i)*2.094395)
            oval(curl.move(0.011,0.144,0.036).pitch(0.16),0.107,0.126,0.064,0xff4c6b,.felt)
        }
        bead(p.move(0.006,0.153,0),0.08,0x9d1333)
    }

    mutating func lemonWheel(_ p: Pose) {
        round(p,0.376,0.062,0xffc700)
        round(p,0.331,0.069,0xfff7b0)
        for index in 0..<8 {
            let segment = p.yaw(Float(index)*0.785398)
            shape(.bud,segment.move(0,0.035,0.088).pitch(1.57),0.078,0.135,0.012,0xffc218,.sugar)
        }
    }

    mutating func flaky(_ p: Pose) {
        // A bent, tapered lamination. Overlapping folds keep the ridges
        // readable even at the 30-point size of a plate on the line.
        for i in [-4,4,-3,3,-2,2,-1,1,0] {
            let u = Float(i)/4
            let position = p.move(sin(u*1.34)*0.338,0.172-0.085*abs(u),0.231-0.317*cos(u*1.37))
                .yaw(-u*1.095).roll(-u*0.295)
            let width: Float = 0.234-0.126*abs(u)
            let height: Float = 0.35-0.189*pow(abs(u),1.65)
            let depth: Float = 0.47-0.27*pow(abs(u),1.36)
            let color = [0xe88b28,0xe17b1e,0xea8721,0xd46a18,0xba4b12][abs(i)]
            oval(position,width,height,depth,color,.sugar)
            if p.scale > 0.72 {
                let gold = position.move(0,0.036,0.011)
                oval(gold,width*0.88,height*0.888,depth*0.913,0xf49a27,.sugar)
                if abs(i) <= 2 {
                    for j in 0...1 {
                        let crust = position.move(j==0 ? -0.043:0.047,height*0.523,0.008).roll(j==0 ? 0.46:-0.46)
                        shape(.almond,crust.pitch(1.58),width*0.092,depth*(j==0 ? 0.47:0.26),0.018,0xffbd50)
                    }
                }
            }
        }
    }

    mutating func onPlate(_ dish: Treat, _ p: Pose, rim: Int = 0x14aca5, serve: Bool = true) {
        let ivory = 0xfff4d9
        var table = p
        if serve {
            round(p.move(0,0.027,0),0.779,0.056,0xe1a779)
            round(p.move(0,0.049,0),0.937,0.064,ivory)
            hoop(p.move(0,0.083,0),0.939,0.083,ivory,.sugar)
            hoop(p.move(0,0.109,0),0.907,0.044,rim)
            hoop(p.move(0,0.125,0),0.856,0.047,ivory)
            table = p.move(0,0.098,0)
        }
        let k = table
        switch dish {
        case .croissant:
            flaky(k.yaw(-0.19))
        case .milk, .lemonade:
            let berryMilk = dish == .milk
            let syrup = berryMilk ? 0xff758e:0xffbf00
            let light = berryMilk ? 0xffc8cb:0xffec7a
            let glass = berryMilk ? 0xffefe0:0xedffe7
            let base = k.move(0,0.03,0)
            round(base,0.344,0.055,glass)
            shape(.drum,base.move(0,0.292,0),0.462,0.558,0.462,glass,.sugar)
            shape(.drum,base.move(0,0.288,0),0.477,0.507,0.477,syrup,.sugar)
            hoop(base.move(0,0.081,0),0.393,0.034,light,.sugar)
            round(base.move(0,0.528,0),0.435,0.06,light,.sugar)
            hoop(base.move(0,0.561,0),0.480,0.047,glass,.sugar)
            round(base.move(0,0.557,0),0.403,0.041,syrup,.sugar)
            for i in 0..<6 {
                let loc = base.yaw(Float(i)*1.0472).move(0,0.572,0.136)
                block(loc.roll(0.16*Float(i)),0.102,0.093,0.111,0.025,i%3 == 0 ? glass : light,.sugar)
            }
            let straw = base.move(0.067,0.596,-0.072).roll(-0.347)
            round(straw,0.053,0.482,ivory)
            for i in -2...2 {
                let strip = straw.move(0,Float(i)*0.096,0)
                round(strip,0.056,0.05,berryMilk ? 0xe43454:0x119969)
            }
            if berryMilk {
                berry(base.move(-0.109,0.474,0.099).yaw(0.321).roll(0.268).scaled(0.84))
            } else {
                lemonWheel(base.move(-0.173,0.617,-0.016).roll(-0.08).yaw(0.63).pitch(1.109))
                leaves(base.move(0.002,0.624,0.089),length:0.134)
            }
        case .karak:
            let blue = 0x168b91, gold = 0xffbd48
            round(k.move(0,0.056,0),0.378,0.103,blue,.sugar)
            shape(.drum,k.move(0,0.247,0),0.595,0.402,0.595,blue,.sugar)
            hoop(k.move(0,0.437,0),0.614,0.052,gold,.brass)
            round(k.move(0,0.433,0),0.56,0.043,ivory)
            round(k.move(0,0.449,0),0.522,0.026,0xc56629,.sugar)
            for s: Float in [-1,1] {
                for n in 0..<3 {
                    let pos = k.move(s*(0.085-Float(n)*0.014),0.465,-0.065+0.064*Float(n))
                    shape(.almond,pos.yaw(s*0.853).pitch(1.57),0.044,0.145-0.019*Float(n),0.009,0xffdf9a)
                }
            }
            shape(.almond,k.move(0,0.465,0).pitch(1.57),0.024,0.34,0.011,0xffe8b1)
            hoop(k.move(0.308,0.263,0).pitch(1.57),0.321,0.067,blue,.sugar)
            for j in 0..<8 {
                let place = k.yaw(0.033+Float(j)*0.7854).move(0,0.26,0.269).pitch(-0.18)
                block(place.roll(0.7854),0.068,0.068,0.023,0.01,ivory)
                bead(place.move(0,0.074,0),0.027,gold,.brass)
            }
        case .bun:
            oval(k.move(0,0.117,0),0.621,0.221,0.582,0xbb4f1b,.sugar)
            shape(.drop,k.move(0,0.216,0),0.715,0.422,0.637,0xe5842a,.sugar)
            for n in 0..<15 {
                let theta = Float(n)*2.39996
                let pos = sqrt(Float(n)/15)
                let seed = k.move(0.216*pos*sin(theta),0.427-pos*pos*0.074,0.188*pos*cos(theta))
                    .yaw(theta).pitch(0.44*pos).yaw(theta*3.5)
                oval(seed,0.032,0.023,0.07,ivory,.sugar)
            }
            oval(k.move(0,0.126,0.271).pitch(-0.29),0.378,0.217,0.119,0xffd469)
            oval(k.move(0,0.123,0.299),0.324,0.149,0.106,0x65311b,.sugar)
            for i in -1...1 {
                oval(k.move(0.089*Float(i),0.13,0.326-0.018*abs(Float(i))).yaw(Float(i)*0.24),0.115,0.104,0.072,0x81411c,.sugar)
            }
        case .roll:
            let trunk = k.move(0,0.293,0).yaw(-0.41).pitch(1.567)
            round(trunk,0.574,0.535,0x8dbc34)
            round(trunk.move(0,0.259,0),0.563,0.039,0xd8e960)
            shape(.swirl,trunk.move(0,0.282,0),0.568,0.045,0.568,ivory)
            bead(trunk.move(0.021,0.281,0),0.056,ivory)
            bead(trunk.move(0.106,0.281,-0.221),0.052,ivory)
            oval(k.move(0,0.555,0).yaw(-0.41),0.351,0.104,0.579,ivory)
            for i in -2...2 {
                oval(k.move(0.042*Float(i),0.617,-0.094*Float(i)).yaw(Float(i)*1.93),0.087,0.082,0.130,
                     i%2==0 ? 0xc2d534:0x789724,.sugar)
            }
        case .tart:
            shape(.drum,k.move(0,0.132,0),0.718,0.266,0.718,0xec932f)
            for i in 0..<20 {
                let side = k.yaw(Float(i)*0.314159).move(0,0.148,0.301).pitch(0.21)
                oval(side,0.126,0.269,0.126,0xeba136,.sugar)
            }
            round(k.move(0,0.238,0),0.65,0.084,ivory)
            for i in 0..<6 {
                let nest = k.yaw(Float(i)*1.04719).move(0,0.27,0.221).pitch(0.25)
                if i%2==0 {
                    berry(nest.scaled(0.885))
                } else {
                    bead(nest.move(0,0.082,0),0.204,0x453882,.sugar)
                    hoop(nest.move(0,0.174,0),0.07,0.019,0x7173b3)
                }
            }
            berry(k.move(-0.03,0.294,0.018).pitch(-0.10).scaled(1.122))
        case .macaron:
            round(k.move(0,0.209,0),0.598,0.113,ivory)
            for s: Float in [-1,1] {
                oval(k.move(0,0.216+s*0.119,0),0.642,0.204,0.642,0xf9628b)
                hoop(k.move(0,0.216+s*0.075,0),0.644,0.075,0xf58c9f)
                for i in 0..<12 {
                    let crumb = k.yaw(Float(i)*0.524)
                    oval(crumb.move(0,0.216+s*0.067,0.282),0.108,0.072,0.108,0xff7294)
                }
            }
            rose(k.move(0.042,0.431,-0.051).roll(-0.195))
        case .fudge:
            for j in 0..<3 {
                let layer = k.move(0,0.057+0.127*Float(j),0).yaw(0.4)
                block(layer,0.559,0.122,0.563,0.05,0x67321f,.felt)
                block(layer.move(0,0.061,0),0.569,0.046,0.581,0.022,j==2 ? 0x773221:0xb35b34,.sugar)
            }
            for i in 0..<6 {
                let m = k.yaw(Float(i)*1.0472)
                oval(m.move(0,0.431,0.091).pitch(0.522).roll(0.44),0.171,0.142,0.107,0xa94f28,.sugar)
            }
            bead(k.move(0,0.541,0.01),0.211,0xe61a24,.sugar)
            stem(k,V3(0,0.61,0),V3(0.069,0.756,-0.04),0.022,0x6a381f)
        case .cake:
            for level in 0..<2 {
                let layer = k.move(0,Float(level)*0.245,0).scaled(level==0 ? 1:0.65)
                round(layer.move(0,0.123,0),0.688,0.253,0xf2a431)
                hoop(layer.move(0,0.117,0),0.703,0.055,0xffdd88)
                round(layer.move(0,0.244,0),0.716,0.078,ivory)
                for i in 0..<12 {
                    let at = layer.yaw(Float(i)*0.5236).move(0,0.211,0.312)
                    oval(at,0.131,0.151-0.044*sin(Float(i)*1.571),0.088,ivory)
                }
            }
            goldStar(k.move(0,0.57,0).pitch(-0.32).scaled(0.355))
        }
    }

    mutating func goldStar(_ p: Pose, color: Int = 0xffcb22, finish: Glaze = .brass) {
        for i in 0..<5 {
            let ray = p.roll(Float(i)*1.256637).move(0,0.202,0)
            shape(.drop,ray,0.443,0.683,0.28,color,finish)
        }
        oval(p,0.612,0.621,0.32,color,finish)
    }
}

