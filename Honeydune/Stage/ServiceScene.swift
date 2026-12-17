import Foundation
import simd

extension KitchenFloor {
    static func life(_ c:inout Clay, state:Shift, t:Float, gentle:Bool=false,
                     hint:RecipeHint? = nil) {
        let shift=state,k=state.kitchen
        let clock=gentle ? 0:t
        let colors=StallPaint.colors(k.district)
        c.cord(V3(-2.61,1.01,-5.219),V3(2.61,1.01,-5.219),droop:0.402,count:13,time:clock,flags:!k.night)
        c.districtLife(k,colors:colors,t:clock)
        if k.district == .mountain {
            for side:Float in [-1,1] {
                c.cloud(Pose(side*3.776,-0.194,1.669+1.708*sin(clock*0.56+side))
                    .yaw(1.571).scaled(1.688))
            }
        }
        for i in shift.stationCells {
            guard let station=shift.tables[i] else { continue }
            var p=position(shift,i,gentle:gentle)
            if station.kind == .skyTray,let other=k.ports.first(where:{$0 != i}) {
                let delta=FloorPlan.center(other)-FloorPlan.center(i)
                p=p.yaw(atan2(-delta.y,delta.x))
            }
            c.station(station,at:p,time:clock,hot:station.waiting>240,gentle:gentle,cable:shift.flightInProgress)
            if shift.warnings && k.carousel.contains(i) && !gentle {
                let high=p.move(0,0.617,0)
                c.hoop(high,1.067,0.097,0xffae0c,.glow)
            }
            if let hint, hint.tile==i, case .use = hint.task {
                let focus=tile(i)
                let color=0xffec73
                let glow=0.079+0.019*sin(clock*5.878)
                for j in 0...3 {
                    let corner=focus.yaw(Float(j)*1.5707963)
                    c.block(corner.move(0,0.051,0.508),0.985,glow,glow,0.029,color,.glow)
                }
            }
            if station.busy || station.hot {
                let amount=station.busy ? station.fraction : 1-Float(station.waiting)/Float(Shift.scorchDelay)
                let color=station.busy ? 0xffcf31 : (amount<0.38 ? 0xf0472a:0x37dc76)
                let line=p.move(0,0.831,0.532).pitch(-0.991)
                c.block(line,0.868,0.158,0.067,0.033,0x3c1b2e,.band)
                c.block(line.move(0,0,0.036),0.803,0.105,0.029,0.014,0x815345,.band)
                if amount>0.02 {
                    c.block(line.move(-0.395*(1-amount),0,0.052),0.789*amount,0.096,0.027,0.013,color,.band)
                }
            }
        }
        for i in 0..<63 where k.wind[i] != .zero {
            let flow=k.wind[i]
            let rug=tile(i).yaw(atan2(flow.x,flow.y))
            c.block(rug.move(0,0.014,0),0.718,0.024,0.996,0.012,colors.flag,.felt)
            let along=(clock*1.39).truncatingRemainder(dividingBy:1)
            for n in 0...1 {
                let fraction=(along+Float(n)*0.5).truncatingRemainder(dividingBy:1)-0.5
                for side:Float in [-1,1] {
                    let mark=rug.move(0.118*side,0.028,0.761*fraction).yaw(-side*1.014)
                    c.block(mark,0.089,0.038,0.348,0.019,0xffdf80)
                }
            }
        }
        if let steam=shift.plume {
            for j in 0..<15 {
                let x=Float(j)
                let puff=Pose(-3.433+x*0.494,0.047+0.073*sin(clock*7.215+x),steam+sin(x*1.96)*0.133)
                c.oval(puff,0.437,0.208,0.338,0xfff2cc,.mist)
                c.bead(puff.move(0.179,0.114,0),0.104,0xfffdf8,.mist)
            }
        }

        for i in 0..<2 {
            let hero=shift.chefs[i]
            let foot=place(hero.spot,0.026)
            let selected=i==shift.chosen
            let tint=hero.role.cloth
            if selected {
                c.hoop(foot,0.867,0.066,0x402027,.band)
                c.hoop(foot.move(0,0.014,0),0.828,0.082,0xfff6c7,.band)
                c.hoop(foot.move(0,0.03,0),0.759,0.097,tint,.band)
            }
            if let step=hero.task,selected,!gentle {
                var origin=hero.spot
                for destination in hero.waypoints {
                    let gap=simd_distance(destination,origin)
                    if gap>0.182 {
                        let count=max(1,Int(gap/0.27))
                        for j in 1...count {
                            let f=Float(j)/Float(count)
                            let next=place(origin+(destination-origin)*f,0.053)
                            c.bead(next,0.098,hero.role.ribbon,.band)
                            c.bead(next.move(0,0.042,0),0.062,0xfffeb9,.band)
                        }
                    }
                    origin=destination
                }
                if step.station==nil {
                    c.hoop(tile(step.position,0.025),0.421,0.062,tint,.glow)
                }
            }
            let scale:Float=0.71
            let body=foot.move(0,hero.bump,0).yaw(hero.facing).scaled(scale)
            let attention:Float
            if let station=hero.tending,shift.tables[station]?.machine?.needsChef==true {
                attention=1
            } else {attention=0}
            let performance=Performance(time:clock,stride:gentle ? 0.12:hero.walkCycle,
                                        running:gentle ? 0:hero.speed,
                                        carry:hero.hand==nil ? 0:1,
                                        mixing:gentle ? 0:attention,
                                        dash:gentle ? 0:Float(hero.dash)/12,
                                        wave:0,cheer:gentle ? 0:Float(hero.cheer)/25,
                                        glance:0,chin:0.262,detail:false)
            let hand=c.baker(hero.role,at:body,performance)
            if let tray=hero.hand {
                let direct=hand.move(0,0.1,0.023)
                let visible=body.move(0,1.298,0.762)
                let at=Pose(direct.origin*0.21+visible.origin*0.79).yaw(hero.facing*0.11)
                c.bundle(tray.food,at:at.scaled(0.736),color:tint)
            }
            if hero.dash>0 && !gentle {
                for n in 1..<5 {
                    let spot=hero.spot-hero.look*Float(n)*0.19
                    c.oval(place(spot,0.113),0.21,0.103,0.17,0xffe8b1,.mist)
                }
            }
        }
        if let parcel=shift.parcel {
            let u=parcel.progress
            let arc=sin(u * Float.pi)
            let point=parcel.start+(parcel.end-parcel.start)*u
            let pos=place(point,0.724+arc*(parcel.dock != nil ? 1.644:1.2))
                .roll(-0.181*sin(6.28318*u))
            if parcel.dock != nil {
                c.block(pos,0.719,0.094,0.689,0.046,0xff9e17,.brass)
                for s:Float in [-1,1] {
                    c.shape(.petal,pos.yaw(1.57*s).move(0,0,0.412),0.346,0.424,0.5,0xffefd8)
                }
            }
            c.bundle(parcel.tray.food,at:pos.move(0,0.069,0).scaled(0.711))
        }
    }
}

