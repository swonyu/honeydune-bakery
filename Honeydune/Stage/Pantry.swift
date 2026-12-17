import Foundation
import simd

extension Clay {
    mutating func bundle(_ food:Parcel, at p:Pose, color:Int=0x107f82) {
        switch food {
        case .plate(let dish):
            onPlate(dish,p,rim:color)
        case .burnt:
            round(p.move(0,0.044,0),0.796,0.085,0x584252)
            oval(p.move(0,0.135,0),0.671,0.277,0.553,0x3b262b)
            for j in -1...1 {
                oval(p.move(Float(j)*0.161,0.253,0).roll(-Float(j)*0.39),0.191,0.145,0.373,0x41262a)
            }
        case .raw(let kind):
            round(p.move(0,0.036,0),0.641,0.074,0xd1662d,.wood)
            hoop(p.move(0,0.076,0),0.679,0.065,0xffc145,.wood)
            ingredients(kind,p.move(0,0.066,0).scaled(0.929))
        case .filling(let dish):
            bowl(p,accent:color,tint:dish.kitchenInk)
            for i in 0..<7 {
                let n=Float(i)
                let topping=p.yaw(n*2.39996).move(0,0.318,0.092+0.097*cos(2.783*n))
                block(topping.roll(0.355*n),0.133,0.091,0.125,0.04,dish.kitchenInk,.sugar)
            }
        case .prepared(let dish):
            if dish == .lemonade {
                for i in 0..<4 {
                    let u=Float(i)
                    lemonWheel(p.move(u*0.093-0.137,0.162+u*0.064,0).roll(-0.81))
                }
            } else if dish == .macaron || dish == .fudge {
                bowl(p,accent:color,tint:dish.kitchenInk)
            } else {
                round(p.move(0,0.035,0),0.73,0.077,0xbf5924,.wood)
                oval(p.move(0,0.153,0),0.669,0.242,0.619,0xffcf7e,.felt)
                oval(p.move(0,0.236,0),0.491,0.132,0.459,dish.kitchenInk,.sugar)
            }
        }
    }

    mutating func bowl(_ p: Pose,accent: Int,tint:Int) {
        round(p.move(0,0.029,0),0.406,0.066,accent)
        shape(.drum,p.move(0,0.164,0),0.664,0.298,0.664,accent)
        hoop(p.move(0,0.291,0),0.695,0.079,0xffecac)
        round(p.move(0,0.293,0),0.62,0.041,tint,.sugar)
    }

    mutating func ingredients(_ kind:Ingredient, _ p:Pose, full:Bool = false) {
        let pale = 0xffeba9
        switch kind {
        case .dough:
            for j in 0..<(full ? 3:1) {
                let r=p.yaw(Float(j)*2.0944+0.46)
                let ball=r.move(0,0.101,full ? 0.22:0)
                    .scaled(full ? 0.755:1.055)
                oval(ball,0.603,0.338,0.452,0xffda82,.felt)
                oval(ball.move(0,0.082,-0.016),0.526,0.223,0.381,0xffe69b,.felt)
                for i in -1...1 {
                    let a=Float(i)
                    let score=ball.move(a*0.117,0.191-a*a*0.022,-0.008).roll(a * -0.301).yaw(0.441)
                    shape(.almond,score.pitch(1.58),0.058,0.225,0.03,0xd68c42,.felt)
                }
            }
        case .berry:
            let amount = full ? 5:3
            for j in 0..<amount {
                let at=p.yaw(Float(j)*6.283185/Float(amount)).move(0,0.049,full ? 0.246:0.174)
                berry(at.pitch(0.506).scaled(1.171))
            }
            if full {berry(p.move(0,0.111,0).pitch(0.44).scaled(1.29))}
        case .pistachio, .dates:
            let n=full ? 7:5
            for i in 0..<n {
                let j=Float(i)
                let at=p.yaw(j*2.399963)
                    .move(0,0.111+0.043*sin(j*1.71),0.068+(full ? 0.203:0.115)*sqrt(j/Float(n)))
                    .pitch(1.26+0.339*sin(j)).roll(j)
                if kind == .dates {
                    shape(.almond,at,0.223,0.363,0.219,0x9b421e,.sugar)
                    oval(at.move(0,0.142,0),0.091,0.056,0.092,0xd58c2e)
                } else {
                    let base=p.yaw(j*2.399963).move(0,0.062,0.11+0.198*j/Float(n)).pitch(1.23)
                    oval(base,0.244,0.378,0.202,0xffd88a)
                    oval(base.move(0,0.026,-0.052),0.191,0.301,0.199,0x97cb24,.sugar)
                }
            }
            if kind == .dates { leaves(p.move(0,0.217,0),length:0.172) }
        case .tea:
            let tin=p.move(0,0.173,0)
            round(tin,0.456,0.341,0x218382)
            hoop(tin.move(0,-0.096,0),0.469,0.043,0xffb033,.brass)
            round(tin.move(0,0.172,0),0.486,0.057,0xffc249,.brass)
            hoop(tin.move(0,0.193,0),0.475,0.062,0xffdd8e)
            round(tin.move(0,0.197,0),0.409,0.033,0x513224,.felt)
            if full {
                for i in 0..<4 {
                    let leaf=p.yaw(Float(i)*1.57).move(0,0.01,0.278)
                    fronds(leaf.scaled(0.37))
                }
            }
            leaves(tin.move(0,0.234,0),length:0.245)
        case .rose:
            if full {
                for i in 0..<3 {
                    let a=p.yaw(Float(i)*2.094).move(0,0.036,0.219)
                    rose(a.pitch(0.29).scaled(1.31))
                }
            } else {
                rose(p.scaled(1.736))
            }
        case .lemon:
            let count=full ? 4:2
            for i in 0..<count {
                let n=Float(i)
                let a=p.yaw(n*6.283185/Float(count)+0.253)
                    .move(0,0.15,full ? 0.226:0.147)
                oval(a.roll(1.149),0.304,0.426,0.302,0xffce04,.sugar)
                leaves(a.move(-0.149,0.218,0),count:2,length:0.147)
            }
            if full {
                lemonWheel(p.move(0,0.314,0).pitch(0.37).scaled(1.034))
            }
        case .carob:
            for j in 0..<(full ? 3:2) {
                let n=Float(j)
                let base=p.move(0,0.063+0.112*n,0).yaw(n*0.638-0.618)
                block(base,0.628,0.096,0.386,0.025,0x5a2c26)
                for a in -1...1 {
                    for side:Float in [-1,1] {
                        block(base.move(Float(a)*0.189,0.066,side*0.086),0.179,0.078,0.154,0.029,0x7e3426,.sugar)
                    }
                }
            }
        case .cream:
            let count=full ? 3:1
            for i in 0..<count {
                let bottle=p.yaw(Float(i)*2.0944).move(0,0,full ? 0.221:0).scaled(full ? 0.827:1)
                round(bottle.move(0,0.151,0),0.325,0.303,0xfff5e0,.sugar)
                oval(bottle.move(0,0.284,0),0.322,0.192,0.316,0xfff5e0,.sugar)
                round(bottle.move(0,0.36,0),0.181,0.169,pale)
                round(bottle.move(0,0.438,0),0.211,0.091,0x2fa2c8)
                round(bottle.move(0,0.159,0),0.333,0.142,0x35bfe5)
            }
        }
    }

    mutating func crate(_ item:Ingredient, _ p:Pose) {
        let apricot=0xe78234
        block(p.move(0,0.044,0),0.851,0.082,0.847,0.038,0x9c4927,.wood)
        block(p.move(0,0.089,0),0.761,0.058,0.779,0.02,item.color,.felt)
        for i in 0..<4 {
            let slat=p.yaw(Float(i)*1.5707963)
            block(slat.move(0,0.147,0.389),0.773,0.166,0.063,0.023,apricot,.wood)
            block(slat.move(0,0.242,0.391),0.818,0.051,0.076,0.018,0xffb84e,.wood)
            block(slat.move(0.381,0.172,0.389),0.118,0.313,0.115,0.026,0xcc5c26,.wood)
            bead(slat.move(0.381,0.333,0.388),0.064,0xffbc42,.brass)
        }
        ingredients(item,p.move(0,0.115,0).scaled(0.949),full:true)
    }
}

