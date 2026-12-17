import Foundation
import simd

struct StallPaint {
    let wall:Int
    let floor:[Int]
    let border:Int
    let flag:Int
    let wood:Int
    let sea:Int
    let foliage:[Int]

    static func colors(_ place:District)->StallPaint {
        switch place {
        case .palm: StallPaint(wall:0x11968f,floor:[0xffd59a,0xffc883],border:0x207d7d,flag:0xfb6342,
                                wood:0xc2602a,sea:0x4fcbce,foliage:[0x207d5d,0x2eb76b,0x84c746])
        case .rose: StallPaint(wall:0xc05456,floor:[0xffd1a8,0xffbd9c],border:0xa44e4d,flag:0xdf3559,
                                wood:0x963b3e,sea:0x4ac9c3,foliage:[0x259747,0x39996d,0xdd4960])
        case .pier: StallPaint(wall:0x1594aa,floor:[0xfedb97,0xf4bb75],border:0x14667c,flag:0xe8543a,
                                wood:0x9f502c,sea:0x46b7d1,foliage:[0x2a835c,0x469d80,0x99bb37])
        case .mountain: StallPaint(wall:0x5765a7,floor:[0xffd0a6,0xf6ba9a],border:0x536593,flag:0x0ba594,
                                    wood:0x9d5143,sea:0x83bbd5,foliage:[0x2e7963,0x479d78,0xd77062])
        case .palace: StallPaint(wall:0x7d3f81,floor:[0xffce98,0xfbb27d],border:0x693956,flag:0xff9f23,
                                  wood:0x84405b,sea:0x7470b7,foliage:[0x306e68,0x349269,0xd9748b])
        }
    }
}

/// The projection and picking math live together so a tap stays attached to
/// its worktop after any screen-size change.
enum KitchenFloor {
    static func camera(_ ratio:Float, center:Float=0.5, scale:Float=1) -> WorldCamera {
        let width:Float=7.79/scale
        let elevation:Float=ratio<1.92 ? 0.929:0.99
        let height=width*ratio
        return WorldCamera(aim:V3(0,0.354,(center-0.5)*height/sin(elevation)),heading:0,
                           elevation:elevation,width:width,height:height)
    }

    static func place(_ spot:TilePoint, _ y:Float=0) -> Pose {Pose(spot.x,y,spot.y)}
    static func tile(_ cell:Int, _ y:Float=0) -> Pose {place(FloorPlan.center(cell),y)}
    static func position(_ stage:Shift, _ cell: Int, gentle:Bool = false) -> Pose {
        let at = tile(cell)
        let frames = stage.changingIn
        guard !gentle,stage.beltPeriod>0,frames<=51, let i=stage.kitchen.carousel.firstIndex(of:cell) else {return at}
        let n=stage.kitchen.carousel.count
        let target=tile(stage.kitchen.carousel[(i+1)%n])
        let t=1-Float(frames)/51
        let f=t*t*(3-2*t)
        let rise=sin(t * .pi)
        let axis=simd_normalize(target.origin-at.origin)
        let along=at.origin+(target.origin-at.origin)*f
        let up=V3(-axis.z*0.341,1.079+0.132*Float(i%2),axis.x*0.341)*rise
        return Pose(along+up).roll(-0.12*sin(2 * .pi*t))
    }

    static func pick(_ stage:Shift, uv:V2, camera:WorldCamera, gentle:Bool = false) -> Command? {
        guard uv.x.isFinite,uv.y.isFinite,uv.x>=0,uv.y>=0,uv.x<=1,uv.y<=1 else {return nil}
        // Compare apparent footprints rather than projecting all taps onto
        // the floor behind a tall station.
        var best:Float=1
        var candidate:Int?
        for n in stage.stationCells {
            guard let station=stage.tables[n] else {continue}
            let p=position(stage,n,gentle:gentle)
            let center=camera.project(p.move(0,station.machine != nil ? 0.604:0.526,0).origin)
            let d=simd_abs((uv-center)*V2(camera.width,camera.height))
            let dx=d.x/0.559
            let dz=d.y/0.606
            let metric=0.46*max(dx,dz)+0.54*sqrt(dx*dx+dz*dz)
            if metric<best {candidate=n;best=metric}
        }
        if let candidate {return .station(candidate)}
        let point=camera.position(uv,on:0)
        if let n=FloorPlan.cell(point) {
            if stage.kitchen.floor.walkable(n) {return .floor(n)}
            if stage.tables[n] != nil {return .station(n)}
        }
        return nil
    }

    static func chef(_ stage:Shift,uv:V2,camera:WorldCamera) -> Int? {
        var d:Float=0.472
        var closest:Int?
        for c in stage.chefs {
            let loc=camera.project(place(c.spot,0.657).origin)
            let gap=simd_length((loc-uv)*V2(camera.width,camera.height))
            if gap<d { d=gap; closest=c.index }
        }
        return closest
    }

    static func set(_ c:inout Clay,kitchen k:Kitchen) {
        let colors=StallPaint.colors(k.district)
        let sea=Pose(0,-0.803,0)
        c.block(sea,45,0.048,45,0.021,colors.sea,.sea)
        for i in 0..<63 {
            if k.water & (UInt64(1)<<i) != 0 { continue }
            let x=i%7
            let z=i/7
            let at=tile(i)
            c.block(at.move(0,-0.424,0),1.001,0.732,1.001,0.057,colors.wood,.wood)
            if z==8 || k.water & (UInt64(1)<<(i+7)) != 0 {
                c.block(at.move(0,-0.284,0.487),0.997,0.094,0.077,0.032,0xffbf58,.wood)
                c.block(at.move(0,-0.646,0.481),0.995,0.123,0.082,0.032,colors.border)
                c.bead(at.move(0,-0.462,0.489),0.079,0xffbb3f,.brass)
            }
            let surface=colors.floor[(x+z)%2]
            if k.district == .pier {
                for g in -1...1 {
                    let plank=at.move(0,-0.068,Float(g)*0.329)
                    c.block(plank,0.993,0.135,0.322,0.029,surface,.wood)
                }
            } else {
                c.block(at.move(0,-0.068,0),0.988,0.135,0.989,0.035,surface,.tile,Float(k.district.id+1))
            }
            if z==0 || (z>0 && k.water & (UInt64(1)<<(i-7)) != 0) {
                c.block(at.move(0,0.031,-0.492),0.994,0.156,0.103,0.034,colors.wall)
            }
            if z==8 || k.water & (UInt64(1)<<(i+7)) != 0 {
                c.block(at.move(0,0.016,0.478),0.997,0.074,0.079,0.023,colors.wall)
            }
            for side in [-1,1] {
                if x+side<0 || x+side>6 || k.water & (UInt64(1)<<(i+side)) != 0 {
                    c.block(at.move(0.485*Float(side),0.024,0),0.119,0.127,0.995,0.038,colors.wall)
                }
            }
            if k.water==0 && (x+z)%3==0 || k.district == .palace && k.tools[i]==nil {
                c.block(at.move(0,0.002,0).yaw(0.785),0.127,0.011,0.127,0.005,0xe69658)
            }
            if let top=k.tools[i] {
                c.workbench(at,kind:top,color:colors.wall)
            }
        }
        if k.ports.count==2 {
            let first=FloorPlan.center(k.ports[0]),last=FloorPlan.center(k.ports[1])
            let delta=last-first
            let side=simd_normalize(V2(-delta.y,delta.x))*0.168
            for s:Float in [-1,1] {
                let start=first+side*s,end=last+side*s
                c.stem(Pose(),V3(start.x,0.595,start.y),V3(end.x,0.595,end.y),0.046,0x50343b)
            }
        }
        let bridge = Pose(0,-0.24,-5.451)
        c.block(bridge,5.862,0.358,1.611,0.11,colors.wood,.wood)
        for n in -8...8 {
            let plank=bridge.move(Float(n)*0.349,0.169,0)
            c.block(plank,0.346,0.074,1.579,0.032,0xe98e4b,.wood)
        }
        for side:Float in [-1,1] {
            let step=bridge.move(side*2.612,0.24,0.24)
            c.round(step,0.238,1.756,colors.border,.wood)
            c.bead(step.move(0,0.901,0),0.313,0xffb734,.brass)
            c.planter(Pose(3.06*side,-0.442,-5.214).scaled(1.863),bright:true)
            c.planter(Pose(3.81*side,-0.391,4.792).scaled(1.62),bright:k.district != .pier)
            let dock=Pose(3.889*side,-0.403,0)
            for i in 0..<4 {
                let post=dock.move(0.031*side,0,2*Float(i)-3.28)
                c.round(post,0.284,1.046,colors.wood,.wood)
                c.hoop(post.move(0,0.409,0),0.338,0.066,0xffdd81)
                let rim=post.move(-0.017*side,0.153,0.189)
                switch k.district {
                case .palm:c.fronds(rim.scaled(1.692),colors:colors.foliage)
                case .rose:
                    c.fronds(rim.scaled(1.584),colors:colors.foliage)
                    c.rose(rim.move(-0.074*side,0.299,0.019).pitch(0.243).scaled(0.742))
                case .pier:
                    c.ringBuoy(rim.move(-0.065*side,0.157,0.001).pitch(-0.956).scaled(0.601))
                case .mountain:
                    c.pine(rim.scaled(0.859))
                case .palace:
                    c.lantern(rim.move(-0.102*side,0.391,0).pitch(-0.55).scaled(0.769))
                }
            }
        }
        waterfront(&c, kitchen:k, colors:colors)
        if k.district == .rose {
            for n in -7...7 {
                c.rose(Pose(Float(n)*0.435,-0.37,-5.832+0.179*sin(Float(n)*0.942)).scaled(1.49))
            }
        }
    }

    /// The towers share a stepped promenade behind the kitchen. A strip
    /// of water keeps the distant street distinct from the playable dock.
    private static func waterfront(_ c:inout Clay,kitchen k:Kitchen,colors:StallPaint) {
        let street=Pose(0,-0.52,-9.671)
        let trim=k.district == .palace ? 0xffbe52:0xffe0a2
        let sand=k.district == .rose ? 0xf7a880:k.district == .mountain ? 0xdfa88b:0xf3be7e
        c.block(street,14,0.642,6.02,0.29,sand,.brick)
        c.block(street.move(0,-0.214,2.893),14,0.114,0.531,0.054,colors.border,.tile)
        for n in -7...7 {
            let foot=Pose(Float(n)*0.703,-0.39,-6.734)
            c.block(foot,0.701,0.4,0.25,0.059,0xbd724a,.brick)
            c.block(foot.move(0,0.158,0.046),0.694,0.154,0.31,0.061,trim,.tile)
            if n%2==0 {
                c.round(foot.move(0,0.223,0.14),0.127,0.498,colors.wood,.wood)
                c.hoop(foot.move(0,0.438,0.14),0.138,0.052,0xffcd76,.brass)
            }
        }
        let facades:[Int]
        switch k.district {
        case .palm:facades=[0xffc28c,0xffdb8d]
        case .rose:facades=[0xffb1a2,0xfadfab]
        case .pier:facades=[0xffe9bd,0x9ad5cb]
        case .mountain:facades=[0xc6835f,0xecaf7c]
        case .palace:facades=[0xffd07d,0xffedc1]
        }
        for i in 0...3 {
            let x=Float(i)
            let loc=Pose(x*1.651-2.402,-0.185,-7.901+0.234*cos(3.69*x))
            c.windTower(loc.yaw(0.15-0.1*x).scaled(1.125),stucco:facades[i%2],
                        accent:colors.wall,dome:i%2 != 0 || k.district == .palace)
            if i<3 {
                let gap=loc.move(0.812,0,-0.155)
                c.fronds(gap.scaled(1.722),colors:colors.foliage)
                if k.night {
                    c.round(gap.move(0,0.536,0.34),0.108,1.07,colors.wood)
                    c.oval(gap.move(0,1.114,0.34),0.306,0.453,0.306,0xffdd68,.glow)
                    c.round(gap.move(0,1.303,0.34),0.327,0.095,colors.border)
                }
            }
        }
    }
}
