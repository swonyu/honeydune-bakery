import Foundation
import simd

struct Performance {
    var time: Float = 0
    var stride: Float = 0
    var running: Float = 0
    var carry: Float = 0
    var mixing: Float = 0
    var dash: Float = 0
    var wave: Float = 0
    var cheer: Float = 0
    var glance: Float = 0
    var chin: Float = 0.12
    var detail = true
}

extension Clay {
    @discardableResult
    mutating func baker(_ who: PastryChef, at root: Pose, _ act: Performance) -> Pose {
        let cat = who == .inky
        let white = 0xfff2db, dough = 0xffdb99
        let body = who.coat, apron = who.cloth, tie = who.ribbon
        let run = act.running
        let step = sin(act.stride)
        let t = act.time + (cat ? 2 : 0)
        let ease: Float = 1 - run
        let breath = ease * sin(t*2.62)
        let hop = 0.032*breath + run*0.104*abs(step) + act.cheer*0.16
        for side: Float in [-1,1] {
            let passing = side*cos(act.stride)
            let lift: Float = run * max(0,passing) * 0.132 + 0.09*act.cheer
            let z = 0.041 + 0.172*run*side*step
            let here = root.move(side*0.145,0.082+lift,z)
            stem(here,V3(0,0,0),V3(0,0.20+hop-lift,-z),0.146,cat ? body : 0xbb6331,.felt)
            oval(here.pitch(-run*0.44*passing),0.207,0.178,0.287,cat ? white : 0x95432e,.felt)
            if act.detail {
                oval(here.move(0,0.021,0.062).pitch(-run*0.33*passing),0.194,0.149,0.184,cat ? white : 0xc96438,.felt)
            }
        }
        let lean = 0.145*run + 0.34*act.dash + 0.12*act.mixing
        let base = root.move(0,0.365+hop,0)
            .pitch(lean).roll(run*step*0.095+act.wave*0.084*(cat ? -1:1))
        let tail = base.move(0,0.008,-0.15).yaw(0.75+0.31*sin(t*3.3)).pitch(0.76+0.27*step*run)
        if cat {
            var a = V3.zero
            for i in 1...7 {
                let u = Float(i)/7
                let b = V3(0,0.24*u*u,-0.31*sin(2.56*u)-0.26*u)
                stem(tail,a,b,0.099, i<7 ? body : white,.felt)
                bead(tail.move(b),0.1, i<6 ? body : white,.felt)
                a = b
            }
        } else {
            shape(.almond,tail.move(0,0,-0.296).pitch(-1.57),0.28,0.71,0.292,body,.felt)
            shape(.almond,tail.move(0,0,-0.525).pitch(-1.57),0.225,0.311,0.227,white,.felt)
        }

        let chest = base.move(0,0.108,0)
        shape(.drop,chest,0.603,0.664,0.598,apron,.bib)
        let pocket = chest.move(0,-0.04,0.308)
        if act.detail {
            block(pocket,0.20,0.135,0.028,0.014,tie,.felt)
            block(pocket.move(0,0.026,0.016),0.204,0.027,0.03,0.013,dough,.felt)
            bead(pocket.move(0,0.006,0.035),0.043,0xffcb36,.brass)
            for x: Float in [-1,1] {
                block(chest.move(x*0.108,0.124,0.216).roll(x * -0.135).pitch(-0.31),0.065,0.198,0.043,0.021,apron,.felt)
                bead(chest.move(x*0.108,0.061,0.276),0.044,0xffbf33,.brass)
            }
        }
        let band = chest.move(0,0.191,0.015)
        oval(band,0.571,0.139,0.536,tie,.felt)
        let knot = band.move(0,-0.020,0.254)
        if cat {
            for side: Float in [-1,1] {
                shape(.drop,knot.move(0.099*side,-0.012,0.004).roll(side*1.44),0.128,0.211,0.111,0x0aa497,.felt)
            }
            bead(knot.move(0,0,0.037),0.101,0x14bcac,.felt)
        } else {
            for side: Float in [-1,1] {
                shape(.almond,knot.move(0.064*side,-0.039,0.012).roll(side*0.91),0.09,0.222,0.08,0x09847d,.felt)
            }
            bead(knot.move(0,0.012,0.04),0.104,apron,.felt)
        }
        let lift = act.carry
        let grip = root.move(0,0.569+hop+0.082*lift,0.616+0.103*act.dash)
        for side: Float in [-1,1] {
            let shoulder = V3(side*0.231,0.59+hop,0.018)
            let swing = side*run*step
            var hand = V3(side*(0.31+run*0.064),0.347+hop+0.064*abs(swing),0.159-0.204*swing)
            let wave = (cat ? side == 1 : side == -1) ? act.wave : 0
            let hi = V3(side*(0.543+0.067*sin(t*7)),0.913+0.099*cos(t*7)+hop,0.34)
            hand += (hi-hand)*max(wave,act.cheer)
            let knead = V3(side*0.172,0.53+0.162*cos(19*t+side)+hop,0.502)
            hand += (knead-hand)*act.mixing
            let hold = V3(side*0.208,0.588+hop,0.555+0.092*act.dash)
            hand += (hold-hand)*lift
            let elbow = (hand+shoulder)*0.5+V3(0.045*side,-0.061,0.015)
            stem(root,shoulder,elbow,0.174,white,.felt)
            bead(root.move(shoulder),0.172,white,.felt)
            bead(root.move(elbow),0.172,white,.felt)
            stem(root,elbow,hand,0.157,body,.felt)
            stem(root,elbow,elbow+(hand-elbow)*0.31,0.181,apron,.felt)
            oval(root.move(hand),0.19,0.203,0.188,cat ? white : 0xffd697,.felt)
            if wave > 0.12 {
                let palm = root.move(hand).pitch(-0.28)
                oval(palm.move(0,0.012,0.087),0.092,0.086,0.022,0xef8771)
                for j in -1...1 {
                    bead(palm.move(0.044*Float(j),0.066-0.017*abs(Float(j)),0.064),0.029,0xf19b81)
                }
            }
        }
        let turn = act.glance - step*run*0.08
        let head = base.move(0,0.709+0.009*breath,0.026)
            .yaw(turn).pitch(-act.chin + act.mixing * 0.205 - 0.06*act.cheer)
            .roll(0.022*sin(t*2.06)+0.085*act.wave*(cat ? -1:1))
        face(who,at:head,act)
        return grip
    }

    mutating func face(_ who: PastryChef, at p: Pose, _ act: Performance) {
        let cat = who == .inky
        let cream = 0xffedcf, fur = who.coat
        let chocolate = 0x381929
        let t = act.time + (cat ? 1.723 : 0)
        let blink = abs((t+1.89).truncatingRemainder(dividingBy:4.72)-2.36)
        let open = min(1,blink*16)
        let ears = 0.024*sin(t*4.3)+0.079*act.running*sin(act.stride)+0.186*act.cheer
        shape(.face,p,1.12,0.879,0.913,fur,.fur,Float(who.rawValue))
        for s: Float in [-1,1] {
            let ear = p.move(s*(cat ? 0.354 : 0.45),cat ? 0.33:0.459,-0.044)
                .roll(-s*((cat ? 0.51:0.533)+ears)).yaw(-s*0.142)
            shape(.ear,ear,cat ? 0.394:0.43,cat ? 0.572:0.896,cat ? 0.281:0.282,fur,.velvet,Float(who.rawValue))
            if act.detail {
                for j in 0..<2 {
                    shape(.almond,p.move(s*(0.523-0.025*Float(j)),-0.133+Float(j)*0.103,-0.002)
                        .roll(-s*(1.89-0.39*Float(j))),0.14,0.252,0.124,fur,.felt)
                }
            }
            let eye = p.move(s*0.209,0.015,0.428).yaw(s*0.27)
            if open > 0.095 && act.cheer < 0.64 {
                oval(eye,0.137,0.154*open,0.075,chocolate,.eye)
                if open > 0.55 {
                    bead(eye.move(-0.017,0.028,0.033),0.041,0xfff7e9,.band)
                    if act.detail { bead(eye.move(0.019,-0.031,0.033),0.018,0xf9c991,.band) }
                }
            } else {
                for k in 0...5 {
                    let x = Float(k)*0.024-0.06
                    bead(eye.move(x,0.014-(x*x)*8,0.008),0.031,chocolate)
                }
            }
            if act.detail {
                let brow = p.move(s*0.223,0.166,0.359)
                    .yaw(s*0.337).roll(-s*0.306)
                oval(brow,0.097,0.031,0.034,cat ? 0xdfac8c : 0xca6c26,.felt)
                if cat {
                    for k in 0...1 {
                        let y: Float = -0.087 - Float(k)*0.059
                        let a = V3(s*0.348,y,0.388)
                        let b = V3(s*0.521,y+0.014-Float(k)*0.057,0.25)
                        stem(p,a,b,0.012,cream,.felt)
                    }
                }
            }
        }
        let mouth = p.move(0,-0.11,0.481)
        shape(.bud,mouth.move(0,0.054,-0.006),0.099,0.064,0.061,cat ? 0xe97a5b : 0x653122,.sugar)
        let happy = 0.44+0.56*max(act.cheer,max(act.wave,0.17+0.16*sin(3.4*t)))
        let grin = mouth.move(0,-0.063*happy-0.014,-0.006).pitch(-0.03)
        shape(.bud,grin,0.146,0.148*happy,0.041,0x6f2426)
        oval(grin.move(0,-0.025*happy,0.014),0.081,0.058*happy,0.018,0xff7870)
        for side: Float in [-1,1] {
            let c = mouth.move(0.053*side,0.017,0.01).pitch(1.57).yaw(-1.57)
            shape(.arc,c,0.073,0.018,0.132,0x5d2d28)
        }
        let hat = p.move(0.015,0.393+0.006*sin(t*4.6),-0.032)
            .roll(cat ? -0.19 : 0.115).pitch(-0.08)
        if cat {
            oval(hat.move(0,0.065,-0.024),0.535,0.283,0.504,who.hat,.felt)
            round(hat.move(0,-0.003,0),0.439,0.083,who.ribbon,.felt)
            oval(hat.move(0,-0.001,0.199).pitch(0.09),0.482,0.071,0.285,who.hat,.felt)
            bead(hat.move(0,0.209,-0.035),0.089,0xffb720,.brass)
            badge(hat.move(0,0.089,0.203).pitch(-0.219))
        } else {
            round(hat.move(0,0.061,0),0.394,0.177,0xfffee9,.felt)
            hoop(hat.move(0,0.017,0),0.416,0.046,who.cloth,.felt)
            oval(hat.move(0,0.21,0),0.538,0.24,0.475,0xfff9e9,.felt)
            for k in 0..<5 {
                let crown = hat.yaw(Float(k)*1.256637)
                oval(crown.move(0,0.22,0.135),0.272,0.265,0.252,0xfff8e4,.felt)
            }
            oval(hat.move(0,0.286,0),0.301,0.199,0.295,0xfff8e4,.felt)
            badge(hat.move(0,0.059,0.196).scaled(0.87))
        }
    }

    mutating func badge(_ p: Pose) {
        oval(p,0.112,0.108,0.039,0xffaf1e,.brass)
        oval(p.move(0,0,0.015),0.077,0.076,0.02,0xffdf53,.brass)
        block(p.move(0,0,0.026).roll(0.785),0.044,0.044,0.015,0.007,0xfffce6)
    }
}
