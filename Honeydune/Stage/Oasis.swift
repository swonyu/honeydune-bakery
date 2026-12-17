import Foundation
import simd

extension Clay {
    mutating func palm(_ p: Pose, breeze: Float, lush: Bool = true) {
        let bark = [0xa65433,0xcb7740,0xcb7e46]
        var trunk = p.roll(-0.16)
        for i in 0..<8 {
            let joint = trunk.move(0,0.13,0)
            let w = 0.244 - 0.0086*Float(i)
            shape(.drum,joint,w,0.29,w,bark[(i%2)+1],.wood)
            if lush { hoop(joint.move(0,0.102,0),w+0.019,0.066,bark[0],.wood) }
            trunk = trunk.move(0,0.218,0).roll(0.045)
        }
        let crown = trunk.roll(0.058*sin(1.327*breeze))
        let count=8
        for i in 0..<count {
            let f=Float(i)
            let tip=sin(f*4.1+1.329*breeze)
            let angle: Float = (i%2==0 ? 0.14 : -0.48)+0.061*tip
            let stem = crown.yaw(f*0.785398).pitch(angle)
            let reach: Float = i%2==0 ? 1.091 : 1.047
            let color = [0x1a9364,0x65be46,0x18a67a,0x86c545][i%4]
            shape(.petal,stem.move(0,0,reach*0.475),0.434,0.985,reach,color,.leaf)
            if lush {
                let count=6
                for a in 0..<count {
                    let u=(Float(a)+0.7)/Float(count)
                    let y=0.493*(0.458*sin(u * .pi)-0.27*u)
                    let leaf = stem.move(0,y,u*reach*0.89)
                        .pitch(-cos(Float.pi*u)*0.62+0.09+0.037*tip)
                    let length=0.369*sin(2.67*u+0.28)
                    for s: Float in [-1,1] {
                        let side = leaf.yaw(s*(0.991-0.279*u)).pitch(0.596)
                        shape(.almond,side.move(0,-0.033,length*0.56).pitch(1.57),0.163,length*1.135,
                              0.097,color,.leaf)
                    }
                }
            }
        }
        for i in 0...2 {
            let bud = crown.yaw(Float(i)*2.094)
            oval(bud.move(0,-0.041,0.136),0.206,0.274,0.216,0xb65a2c,.felt)
        }
    }

    mutating func fronds(_ p: Pose, colors: [Int] = [0x167f58,0x22a762,0x8ac83d], full: Bool = false) {
        for j in 0..<(full ? 12:7) {
            let u=Float(j)
            let leaf=p.yaw(u*2.3996).pitch(0.38+0.82*abs(sin(u*1.391)))
            let height: Float = 0.405+0.126*cos(4.39*u)
            shape(.almond,leaf.move(0,height*0.394,0),0.168,height,0.109,colors[j%colors.count],.leaf)
        }
    }

    mutating func planter(_ p:Pose, bright: Bool = false) {
        let pot=bright ? 0x138f98 : 0xc66039
        shape(.drum,p.move(0,0.18,0),0.457,0.357,0.457,pot)
        hoop(p.move(0,0.323,0),0.502,0.081,pot)
        hoop(p.move(0,0.204,0),0.437,0.041,0xffce79)
        round(p.move(0,0.331,0),0.382,0.039,0x613328)
        fronds(p.move(0,0.325,0),full:true)
        if bright {
            for j in 0..<4 {
                let leaf=p.move(0,0.332,0).yaw(Float(j)*1.57).pitch(Float(j)*0.32)
                rose(leaf.move(0,0.32,0.072).scaled(0.589))
            }
        }
    }

    mutating func brassBell(_ p:Pose, ring:Float = 0) {
        let gold = 0xffb723
        let honey = 0xd76b0f
        let plum = 0x472235
        round(p.move(0,0.053,0),0.675,0.105,plum)
        hoop(p.move(0,0.064,0),0.703,0.044,0x8e4130)
        round(p.move(0,0.112,0),0.588,0.04,honey,.brass)
        round(p.move(0,0.142,0),0.482,0.113,plum)
        let cap = p.move(0,0.239,0).roll(ring*0.11)
        shape(.bell,cap.move(0,0.037,0),0.643,0.281,0.643,gold,.brass)
        hoop(cap.move(0,-0.073,0),0.643,0.044,0xffd85a,.brass)
        round(cap.move(0,0.157,0),0.218,0.046,honey,.brass)
        let push=cap.move(0,0.172-0.05*abs(ring),0)
        round(push.move(0,0.062,0),0.068,0.192,gold,.brass)
        round(push.move(0,0.126,0),0.232,0.061,0xffc947,.brass)
        oval(push.move(0,0.141,0),0.216,0.066,0.216,gold,.brass)
        oval(cap.move(-0.142,0.104,0.162).yaw(-0.691).pitch(-0.721).roll(-0.81),
             0.109,0.054,0.033,0xffed91,.glow)
    }

    mutating func cord(_ a:V3,_ b:V3, droop:Float, count:Int, time:Float, flags:Bool = true) {
        let palette=[0x119b9a,0xffac27,0xf35744,0xffe193,0x1983a0]
        var last=a
        let pieces=max(8,count*2)
        let point: (Float)->V3 = { u in
            a+(b-a)*u-V3(0,4*u*(1-u)*droop,0)
        }
        for i in 1...pieces {
            let next=point(Float(i)/Float(pieces))
            stem(Pose(),last,next,0.027,0x77412b)
            last=next
        }
        guard count>0 else {return}
        let size=min(0.352,simd_distance(a,b)/Float(count+1))
        for i in 1...count {
            let x=Float(i)/Float(count+1)
            let at=point(x)
            let tilt=atan2(b.y-a.y-4*droop*(1-2*x),b.x-a.x)
            let loc=Pose(at).roll(tilt).pitch(-0.131+0.105*sin(1.54*time+Float(i)))
            if flags && i%4 != 0 {
                let dye=palette[(i-1)%palette.count]
                block(loc.move(0,-0.021,0),size*0.94,0.045,0.051,0.018,dye)
                shape(.wedge,loc.move(0,-size*0.591,0).pitch(1.57),size*0.949,0.166,size*1.152,dye,.felt)
                let mark=loc.move(0,-size*0.369,0.018)
                block(mark.roll(0.785),size*0.211,size*0.211,0.015,0.006,0xfff1bb)
            } else {
                round(loc.move(0,-0.052,0),size*0.26,0.14,0x4d3433)
                oval(loc.move(0,-0.139,0),size*0.48,size*0.561,size*0.48,0xffdb65,.glow)
            }
        }
    }

    mutating func windTower(_ p:Pose, stucco:Int=0xffce86, accent:Int=0x128587, dome:Bool = false) {
        let lip = 0xffecb2
        let wall=p.move(0,0.602,0)
        block(wall,0.866,1.286,0.821,0.042,stucco,.brick)
        for i in 0..<2 {
            for s: Float in [-1,1] {
                let trim=wall.move(s*0.197,Float(i)*0.417-0.183,0.402)
                block(trim,0.162,0.24,0.082,0.036,accent)
                oval(trim.move(0,0.105,0),0.166,0.137,0.078,accent)
                block(trim.move(0,-0.123,0),0.206,0.047,0.127,0.015,lip)
            }
        }
        let roof=p.move(0,1.247,0)
        block(roof,0.997,0.121,0.998,0.043,lip)
        block(roof.move(0,0.093,0),0.969,0.069,0.966,0.029,stucco)
        if dome {
            round(roof.move(0,0.155,0),0.806,0.11,accent)
            shape(.drop,roof.move(0,0.37,0),0.851,0.661,0.842,accent,.sugar)
            bead(roof.move(0,0.728,0),0.131,0xffb12d,.brass)
            shape(.point,roof.move(0,0.863,0),0.081,0.292,0.081,0xffc333,.brass)
        } else {
            for i in 0..<4 {
                let tower=roof.yaw(Float(i)*1.570796)
                block(tower.move(0,0.326,0.293),0.596,0.459,0.024,0.012,accent)
                for j in -1...1 {
                    block(tower.move(Float(j)*0.293,0.326,0.34),
                          0.096,0.459,0.142,0.024,stucco)
                }
            }
            block(roof.move(0,0.572,0),0.862,0.113,0.866,0.03,lip)
            block(roof.move(0,0.655,0),0.798,0.069,0.796,0.029,stucco)
        }
    }

    mutating func cloud(_ p: Pose, color: Int = 0xfff5d8) {
        oval(p,1.426,0.247,0.234,color,.mist)
        for i in 0...3 {
            let x=Float(i)
            let size=0.419+0.114*sin(x*3.61)
            bead(p.move(-0.432+x*0.231,0.055+0.091*sin(x*1.28),0),size,color,.mist)
        }
    }

    mutating func launch(_ p:Pose, time:Float, hull:Int = 0xe05838) {
        let ship = p.move(0,0.065+0.033*cos(2.39*time),0).roll(sin(1.87*time)*0.041)
        oval(ship,1.019,0.231,0.47,hull,.wood)
        oval(ship.move(0,0.066,0),1.016,0.126,0.443,0xffda94,.wood)
        round(ship.move(0,0.393,0),0.037,0.691,0x79432a,.wood)
        for sign: Float in [-1,1] {
            let sheet=ship.move(0.169*sign,0.403,0).roll(3.14+sign*0.296)
            shape(.wedge,sheet.pitch(1.57),0.306,0.18,0.476,sign>0 ? 0xffedc7:0xffbb32,.felt)
        }
        shape(.wedge,ship.move(0.101,0.68,0).roll(1.57).pitch(1.57),0.152,0.136,0.228,hull,.felt)
    }
}

