import Foundation
import simd

/// The front door is the chefs' stall. No movie textures. The poses, food,
/// clouds, palms and little boat are lit by the same sun as the kitchens.
enum Marina {
    static func portrait(aspect: Float, time t: Float, gentle: Bool = false) -> WorldCamera {
        let width: Float = max(3.674,5.667/aspect)
        let height=width*aspect
        let wave=gentle ? 0 : 0.023*sin(0.789*t)
        return WorldCamera(aim:V3(0,1.017+height*0.014,0),heading:wave,elevation:0.344,
                           width:width,height:height)
    }

    static func set(_ c: inout Clay, time t: Float, gentle: Bool = false,
                    district:District = .palm) {
        let scene=MarketScene(place:district)
        let sunset=scene.sunset
        let ivory = 0xffedbb
        let sea:Float = -0.46
        c.block(Pose(0,0.91,-9.246),25,30,0.204,0.065,0x74d7f2,.sky)
        c.block(Pose(0,sea-0.052,0),25,0.097,16.5,0.033,scene.lagoon,.sea)
        c.bead(Pose(1.157,1.083,-8.658),0.936,sunset>0.5 ? 0xfff3a4:0xfffaab,.glow)
        for i in 0...4 {
            let n=Float(i)
            let hue = sunset>0.5 ? 0xffb49d : 0xffedd2
            c.cloud(Pose(-1.922+n*1.08+0.19*sin(t*0.23+n*2.754),0.23+0.43*cos(n*3.6),-7.887)
                .scaled(0.893+0.222*cos(n*4.0)),color:hue)
        }
        c.cloud(Pose(-1.383+0.4*sin(t*0.271),1.476,-8.078).scaled(0.926))
        c.cloud(Pose(1.447+0.15*sin(t*0.31),1.914,-7.804).scaled(0.757))
        for i in -4...4 {
            let x=Float(i)
            let h=abs(sin(x*2.7))
            let loc=Pose(0.712*x,sea,-6.177+0.173*cos(x*4.66))
            c.oval(loc,1.341,0.247,1.423,0xffbd75,.brick)
            if district == .pier && i == 0 {continue}
            c.windTower(loc.move(0,0.115,0).yaw(0.554*sin(4.0*x)).scaled(0.416+0.205*h),
                        stucco:i%2==0 ? 0xf19a64:0xffd992,
                        accent:i%3==0 ? 0x357f96:0xb4584d,dome:i%3==0)
        }
        for i in 0..<6 {
            let x=Float(i)
            let loc=Pose(x*0.76-1.479,sea + 0.078, -5.32+cos(4.52*x)*0.151)
            if i%3 == 0 {
                c.palm(loc.roll(-0.17).scaled(0.301),breeze:t+x,lush:false)
            } else {
                c.fronds(loc.scaled(0.864+0.154*sin(3*x)))
            }
        }
        c.launch(Pose(0.36+0.347*cos(t*0.569),sea,-4.784).yaw(0.35).scaled(0.50),time:t)
        for s: Float in [-1,1] {
            let point = Pose(2.087*s,sea,-3.54)
            c.oval(point,1.804,0.66,1.712,0xe69356,.brick)
            c.windTower(point.move(s*0.08,0.252,0).scaled(0.755),stucco:0xffbf74,dome:s<0)
            c.fronds(point.move(-s*0.479,0.254,0.131),full:true)
            let near=Pose(s*2.027,-0.194,-1.525)
            if district == .mountain {c.pine(near.scaled(1.168))}
            else if district == .rose {c.hibiscus(near.scaled(1.217),t+s)}
            else {c.palm(near.roll(s*0.17).scaled(s>0 ? 1.276 : 1.166),breeze:t+s)}
            c.fronds(near.move(-0.13*s,0.189,0.135).scaled(1.416),full:true)
            c.planter(Pose(s*1.61,0,-0.136).scaled(1.62),bright:true)
        }
        scene.scenery(&c,time:t)
        c.cord(V3(-2.39,2.63,-1.971),V3(2.36,2.78,-1.914),droop:0.595,count:15,time:t,flags:district != .palace)

        // Polished stage, turned corner posts and a brass bell with its own spring.
        let stall=Pose(-0.024,0,0)
        c.block(stall.move(0,-0.234,0),4.271,0.452,2.346,0.091,0x9c3b32,.wood)
        for i in -4...4 {
            c.block(stall.move(Float(i)*0.476,-0.035,0),0.471,0.083,2.347,0.023,0xde8845,.wood)
        }
        for s: Float in [-1,1] {
            let post = stall.move(1.369*s,0.24,-0.839)
            c.round(post,0.174,0.547,0xae5835,.wood)
            c.bead(post.move(0,0.261,0),0.259,0xf59934,.brass)
        }
        c.block(stall.move(0,0.324,-0.844),2.737,0.086,0.113,0.027,0xc4612a,.wood)
        c.block(stall.move(0,0.384,-0.844),2.796,0.043,0.131,0.016,0xf69d43,.wood)
        let desk = stall.move(0,0.446,1.047)
        c.block(desk.move(0,-1.65,0),4.829,3.228,0.891,0.081,0x843937,.wood)
        for i in -5...5 {
            let x=Float(i)
            c.block(desk.move(0.427*x,-1.62,0.451),0.422,3.137,0.106,0.031,i%2==0 ? 0x9a3f31:0x92382b,.wood)
        }
        c.block(desk,4.982,0.148,1.288,0.057,0xdf713c,.wood)
        c.block(desk.move(0,0.004,0.606),4.942,0.062,0.08,0.028,0xffab4f,.wood)
        c.block(desk.move(0,0.065,0),4.962,0.066,1.259,0.03,0xffda8b,.wood)
        let drape=desk.move(0,-0.115,0.534)
        c.block(drape,4.869,0.189,0.082,0.035,0xffb340,.wood)
        for i in -7...7 {
            let x=Float(i)
            let stripe=drape.move(x*0.331,-0.106,0.02)
            let tint = i%2==0 ? scene.awning : 0xffe5b2
            c.block(stripe,0.331,0.231,0.163,0.031,tint,.felt)
            c.oval(stripe.move(0,-0.097,0),0.329,0.271,0.149,tint,.felt)
            c.block(stripe.move(0,0.102,0.031),0.332,0.029,0.129,0.012,tint)
        }
        for s: Float in [-1,1] {
            let cloth=desk.move(s*1.101,0.091,0.06)
            c.block(cloth,1.061,0.029,1.093,0.013,s<0 ? 0xff8970:0x52c8c1,.cloth)
            c.block(cloth.move(0,0,0.531),1.069,0.03,0.046,0.012,ivory)
        }
        let tap = gentle ? 0 : pow(max(0,cos(1.437*t)),24)*sin(30*t)
        c.brassBell(desk.move(0,0.103,0.09).scaled(0.846),ring:tap)

        for chef in PastryChef.allCases {
            let cat = chef == .inky
            let s:Float = cat ? 1 : -1
            let side = t+(cat ? 2.233 : 0)
            let sway:Float = gentle ? 0:0.034*sin(side*2.13)
            let pivot = 0.102+0.236*max(0,sin(side*0.89))
            let lift: Float = cat ? 0.262 : 0.216
            c.block(Pose(0.732*s,lift*0.5,0),0.856,lift,0.864,0.048,0xcc682d,.wood)
            let body=Pose(0.732*s,lift+0.008,0.002+s*0.039).yaw(-s*pivot)
            let hello = max(0,cos(0.863*side))
            let pose=Performance(time:t,wave:gentle ? 0.15 : pow(hello,3),glance:s*pivot*0.776+sway,
                                 chin:0.197+0.019*sin(t*2.7))
            c.baker(chef,at:body,pose)
            let plate = desk.move(s*1.026,0.111,0.129)
            let order: Treat = cat ? scene.plate.1:scene.plate.0
            c.onPlate(order,plate.scaled(cat ? 0.844 : 0.953),rim:cat ? 0xf35444:0x159684)
            let flank=desk.move(s*1.764,0.103,-0.139).yaw(-0.352)
            c.onPlate(cat ? .milk:.karak,flank.scaled(0.883),serve:false)
        }
        for s: Float in [-1,1] {
            let prop=desk.move(1.917*s,0.14,0.429)
            c.fronds(prop.scaled(0.914),full:true)
            c.rose(prop.move(-0.094*s,0.071,0.093).pitch(0.522).scaled(0.797))
        }
    }
}
