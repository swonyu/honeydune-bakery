import Foundation
import simd

extension Shift {
    /// The player directs the selected chef. Switching lets the other
    /// cook finish the station route already in progress.
    @discardableResult
    mutating func send(_ command:Command, as who:Int? = nil) -> Bool {
        let id = who ?? chosen
        guard !ended, chefs.indices.contains(id) else { return false }
        if case .stick = command {} else if !isTeam || id==chosen {help=nil;helpTicks=0}
        switch command {
        case .station(let cell):
            guard tables.indices.contains(cell), let counter=tables[cell] else { return false }
            let chef=chefs[id]
            if let spot=chef.line.last ?? chef.focus,spot == cell {
                if let tending=chef.tending, cell==tending && counter.ready {
                    return use(cell,by:id)
                }
                return true
            }
            // A tap on a new supply crate deliberately leaves a hot oven
            // working. A tap on a later recipe step queues it for pickup.
            if let current=chef.tending, chef.line.isEmpty,
               let tool=tables[current], tool.busy && tool.machine?.needsChef == false,
               case .crate = counter.kind,
               tool.item?.food.advance(at:counter.kind) == nil {
                chefs[id].tending=nil
            }
            if chefs[id].task?.station != nil || chefs[id].tending != nil || parcel?.receiver == id {
                if chefs[id].line.count<Self.maxLine {
                    chefs[id].line.append(cell)
                    return true
                }
                notify(id, "Route full. Tap the floor to clear it.")
                return false
            }
            chefs[id].stop()
            return start(.use(cell),for:id)
        case .floor(let cell):
            guard kitchen.floor.walkable(cell) else {return false}
            chefs[id].stop()
            return start(.walk(cell),for:id)
        case .stick(let requested):
            guard requested.x.isFinite,requested.y.isFinite else {return false}
            let axis=simd_clamp(requested,TilePoint(repeating:-1),TilePoint(repeating:1))
            let power=simd_length(axis)
            if power < 0.11 {
                chefs[id].stick = .zero
            } else {
                if chefs[id].focus != nil || chefs[id].task != nil || !chefs[id].line.isEmpty { chefs[id].stop() }
                chefs[id].stick=axis/max(power,1)
                chefs[id].aim(axis)
            }
            return true
        case .use:
            if let work=chefs[id].tending {
                if tables[work]?.ready==true { return use(work,by:id) }
                return true
            }
            guard let tile=closestStation(for:id) else {
                notify(id, "Move closer or tap a station.")
                return false
            }
            if parcel?.receiver==id { return false }
            let axis=chefs[id].stick
            chefs[id].stop()
            chefs[id].aim(FloorPlan.center(tile)-chefs[id].spot)
            let did=use(tile,by:id)
            if chefs[id].tending==nil { chefs[id].stick=axis }
            return did
        case .pass: return pass(from:id)
        case .dash:
            guard chefs[id].cooldown==0 else { return false }
            let hero=chefs[id]
            if hero.tending != nil { chefs[id].stop() }
            chefs[id].dash=12
            chefs[id].cooldown=Shift.dashDelay
            emit(.dashing(id))
            return true
        case .cancel:
            chefs[id].stop()
            return true
        }
    }

    func closestStation(for id:Int) -> Int? {
        guard chefs.indices.contains(id) else { return nil }
        let hero=chefs[id]
        var near: Int?
        var rank=Float.greatestFiniteMagnitude
        for tile in stationCells {
            let v=FloorPlan.center(tile)-hero.spot
            let d=simd_length(v)
            guard d <= 1.23, d>0.05, min(abs(v.x),abs(v.y))<=0.716 else { continue }
            let facing=simd_dot(v/d,hero.look)
            let score=d-facing*0.663
            if score<rank {near=tile;rank=score}
        }
        return near
    }

    @discardableResult
    mutating func start(_ step:KitchenStep, for id:Int) -> Bool {
        let tile=step.position
        let goals=step.station != nil ? kitchen.sides(of:tile) : [tile]
        let hero=chefs[id]
        guard let route=kitchen.floor.route(from:hero.spot,to:goals,avoiding:chefs[1-id].spot) else {
            chefs[id].line.removeAll(keepingCapacity:true)
            let farRoof=isTeam ? "Ask your partner to work on the other roof." : "Switch chefs to reach the other roof."
            notify(id, kitchen.bridge ? farRoof : "That spot is out of reach.")
            return false
        }
        chefs[id].task=step
        chefs[id].waypoints=route
        chefs[id].replan=0
        chefs[id].stick = .zero
        return true
    }

    mutating func moveChef(_ id:Int) {
        if chefs[id].task==nil, chefs[id].tending==nil, parcel?.receiver != id,
           !chefs[id].line.isEmpty {
            let next=chefs[id].line.removeFirst()
            _=start(.use(next),for:id)
        }
        let hero=chefs[id]
        var scalar:Float=hero.dash>0 ? 8.45:3.86
        let previous=hero.spot
        if let plume, abs(plume-previous.y)<0.31 && hero.dash==0 {
            if hero.wet==0 { emit(.smoke(id)) }
            chefs[id].wet=26
        }
        if hero.dash==0 && hero.wet>0 { scalar *= 0.53 }
        var arrived=false
        var delta=TilePoint.zero
        if let waypoint=hero.waypoints.first {
            let distance=simd_distance(previous,waypoint)
            if distance>0.001 {
                let dir = (waypoint-previous)/distance
                scalar *= boost(at:previous, direction:dir)
                let step=min(scalar/60,distance)
                delta=dir*step
                arrived=step>=distance-0.00001
                chefs[id].aim(dir)
            } else { delta=waypoint-previous;arrived=true }
        } else if hero.stick != .zero || hero.dash>0 {
            let dir=hero.dash>0 ? hero.look : hero.stick
            delta=dir*(scalar*boost(at:previous,direction:dir)/60)
        }
        let reached=delta == .zero ? previous : kitchen.floor.slide(previous,by:delta)
        chefs[id].spot=reached
        let travel=simd_distance(previous,reached)
        chefs[id].stepAnimation(min(1,travel*15.55))
        guard let job=hero.task,let target=hero.waypoints.first else { return }
        if arrived && simd_distance(reached,target)<0.00071 {
            chefs[id].spot=target
            // A pass reserves the receiving hand. Preserve both the current
            // job and its queue until the tray has actually landed.
            if hero.waypoints.count==1 && job.station != nil && parcel?.receiver == id { return }
            chefs[id].waypoints.removeFirst()
            if chefs[id].waypoints.isEmpty {
                chefs[id].task=nil
                chefs[id].dash=0
                if case .use(let square)=job {
                    chefs[id].aim(FloorPlan.center(square)-target)
                    if !use(square,by:id) { chefs[id].line.removeAll(keepingCapacity:true) }
                }
            }
        } else if travel<0.0001 {
            chefs[id].replan+=1
            if chefs[id].replan>=5 { _=start(job,for:id) }
        } else { chefs[id].replan=0 }
    }

    private func boost(at spot:TilePoint, direction:TilePoint) -> Float {
        guard let tile=FloorPlan.cell(spot) else { return 1 }
        return 1+max(0,simd_dot(direction,kitchen.wind[tile]))*0.895
    }

    /// A chef in a doorway can be squeezed past. Yield without ever forcing
    /// a player into water, pushing a working chef away, or deadlocking a route.
    mutating func resolveCrowding() {
        let vector=chefs[1].spot-chefs[0].spot
        let distance=simd_length(vector)
        guard distance < 0.571 else {return}
        let direction=distance>0.0001 ? vector/distance:TilePoint(1,0)
        let depth=0.571-distance
        let routing0=chefs[0].task != nil, routing1=chefs[1].task != nil
        let relative=chefs[0].stick-chefs[1].stick
        if !routing0 && !routing1 && simd_length_squared(relative)>0.4 &&
            simd_dot(chefs[0].stick,chefs[1].stick) < -0.06 &&
            simd_dot(relative,direction)>0 {
            // Two directly steered cooks sidestep in opposite directions.
            // A narrow single-tile gap gets the same little hop as a route.
            let forward=simd_normalize(relative)
            let shoulder=TilePoint(-forward.y,forward.x)
            let side=simd_dot(shoulder,vector) < 0 ? -shoulder:shoulder
            let makeSpace=side*min(0.107,max(0,(0.605-abs(simd_dot(shoulder,vector)))*0.5))
            chefs[0].spot=kitchen.floor.slide(chefs[0].spot,by:-makeSpace)
            chefs[1].spot=kitchen.floor.slide(chefs[1].spot,by:makeSpace)
        } else if !routing0 && !routing1 {
            let a=chefs[0].spot,b=chefs[1].spot
            let plane=kitchen.floor
            var bestA=a,bestB=b,best=distance
            let left=TilePoint(-direction.y,direction.x)
            let axes=[direction,left,-left,
                      (direction+left)*0.707107,(direction-left)*0.707107]
            for axis in axes {
                let along=simd_dot(vector,axis)
                let across=max(0,simd_length_squared(vector)-along*along)
                let push=0.501*(sqrt(max(0,0.574*0.574-across))-along)*axis
                let a2=plane.slide(a,by:-push)
                let b2=plane.slide(b,by:push)
                if let work=chefs[0].tending, simd_distance(a2,FloorPlan.center(work))>1.239 { continue }
                if let work=chefs[1].tending, simd_distance(b2,FloorPlan.center(work))>1.239 { continue }
                let separation=simd_distance(a2,b2)
                if separation>best {
                    bestA=a2; bestB=b2; best=separation
                    if best>=0.571 { break }
                }
            }
            chefs[0].spot=bestA
            chefs[1].spot=bestB
        } else if !routing0 && !chefs[0].occupied {
            chefs[0].spot=kitchen.floor.slide(chefs[0].spot,by:-direction*depth)
        } else if !routing1 && !chefs[1].occupied {
            chefs[1].spot=kitchen.floor.slide(chefs[1].spot,by:direction*depth)
        }
        let still=simd_distance(chefs[0].spot,chefs[1].spot)
        if still<0.516 {
            let jumping=routing0 ? 0:1
            let lift=0.46*(1-still/0.516)
            chefs[jumping].bump=max(chefs[jumping].bump,lift)
        }
    }
}

