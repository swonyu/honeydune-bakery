import Foundation
import simd

/// A single next action, shared by the visual guide and VoiceOver.
/// Use real reachable tiles and the live order, including sky trays.
struct RecipeHint: Sendable, Equatable {
    enum Intent: Sendable, Equatable {
        case use(Int)
        case change(Int)
        case wait(Int)
        case moving(Int)
        case rest
    }
    let task: Intent
    let text: String
    let dish: Treat?
    let step: Int
    var tile: Int? {
        switch task {
        case .use(let tile), .wait(let tile), .moving(let tile): tile
        default: nil
        }
    }
}

extension Shift {
    func available(_ cell:Int, for id:Int) -> Bool {
        guard chefs.indices.contains(id), tables.indices.contains(cell),tables[cell] != nil else {return false}
        if !kitchen.bridge { return true }
        return kitchen.floor.route(from:chefs[id].spot,to:kitchen.sides(of:cell)) != nil
    }

    func nearest(_ kind:Worktop, to id:Int, empty:Bool = true) -> Int? {
        let start=chefs[id].spot
        var best:Float=1000
        var chosen:Int?
        for cell in stationCells {
            guard let table=tables[cell], table.kind==kind,
                  (!empty || table.item == nil),available(cell,for:id) else { continue }
            let distance=simd_distance_squared(start,FloorPlan.center(cell))
            if best>distance { best=distance;chosen=cell }
        }
        return chosen
    }

    func recipe(for food:Parcel?, prefer: Treat? = nil) -> Treat? {
        guard let food else { return prefer ?? activeOrder?.dish }
        if let dish=prefer, food.stage(for:dish) != nil { return dish }
        if let first=activeOrder?.dish, food.stage(for:first) != nil { return first }
        return queue.first(where:{food.stage(for:$0.dish) != nil})?.dish ??
            kitchen.menu.first(where:{food.stage(for:$0) != nil})
    }

    func hint(for id:Int, prefer:Treat? = nil) -> RecipeHint {
        let hero=chefs[id]
        let other=1-id
        let mate=chefs[other]
        let plate=hero.hand?.food
        var goal=recipe(for:plate,prefer:prefer)
        // Berries can become either milk or a tart. Across two docks,
        // different pinned tickets must not bounce the same berries back.
        if isTeam && kitchen.bridge && plate == .raw(.berry),
           let here=queue.first(where:{$0.dish.prep == .berry && nearest($0.dish.method[1],to:id,empty:false) != nil}) {
            goal=here.dish
        }
        func next(_ intent:RecipeHint.Intent, _ text:String,_ step:Int = 0,_ dish:Treat? = nil) -> RecipeHint {
            RecipeHint(task:intent,text:text,dish:dish ?? goal,step:step)
        }
        func handover(_ step:Int) -> RecipeHint {
            next(.change(other),"Switch to \(mate.role.name)",step)
        }
        func discard(_ label:String) -> RecipeHint {
            if let bin=nearest(.compost,to:id) { return next(.use(bin),label) }
            return next(.rest,"Set down this batch")
        }
        if let active=hero.tending, let t=tables[active] {
            let dish=recipe(for:t.item?.food,prefer:prefer)
            let mark=dish.flatMap { t.item?.food.stage(for:$0) } ?? 1
            let label:String
            switch t.kind {
            case .tool(.oven): label="Baking"
            case .tool(.press): label="Blending"
            case .tool(.kettle): label="Simmering"
            case .tool(.mixer): label="Whisking"
            case .tool(.board): label="Chopping"
            default: label="Catching"
            }
            return next(.wait(active),"\(label)…",max(0,mark-1),dish)
        }
        if let target=hero.task?.station, let station=tables[target] {
            let step=goal.flatMap { plate?.stage(for:$0) } ?? 0
            return next(.moving(target),"To the \(station.kind.title.lowercased())",step)
        }
        if hero.task != nil { return next(.rest,"On the move") }
        if parcel?.receiver==id { return next(.rest,"Catch the tray") }
        if plate == .burnt { return discard("Clear this batch") }
        guard let goal else {
            return plate==nil ? next(.rest,"Read the ticket") : discard("Clear this batch")
        }

        if let tray=plate {
            if case .plate(let dish)=tray, !queue.contains(where:{$0.dish==dish}) {
                if let bin=nearest(.counter,to:id) { return next(.use(bin),"Save this plate") }
                return discard("Clear this plate")
            }
            guard let mark=tray.stage(for:goal),mark<goal.steps.count else {
                return discard("Clear this batch")
            }
            let work=goal.steps[mark]
            if let target=nearest(work,to:id) {
                return next(.use(target),actionName(work),mark)
            }
            if let occupied=nearest(work,to:id,empty:false) {
                if let counter=nearest(.counter,to:id) {
                    return next(.use(counter),"Free your hands",mark)
                }
                return next(.wait(occupied),"Station in use",mark)
            }
            // If a delivery arrived while we were cooking, make space
            // for it before asking our partner to send another batch.
            if let inbound=kitchen.ports.first(where:{available($0,for:id)}),
               tables[inbound]?.item != nil || parcel?.dock==inbound {
                if let counter=nearest(.counter,to:id) {
                    return next(.use(counter),"Set down for sky tray",mark)
                }
                return discard("Free hands for tray")
            }
            if let dock=nearest(.skyTray,to:id), let landing=kitchen.ports.first(where:{$0 != dock}) {
                if tables[landing]?.item != nil { return handover(mark) }
                if parcel != nil { return next(.wait(dock),"Tray in flight",mark) }
                return next(.use(dock),"Send across",mark)
            }
            if kitchen.bridge { return handover(mark) }
            return discard("Clear this batch")
        }

        // A sky tray is the only route across the canal. Clear the landing
        // pad even when another recipe has moved to the front of the queue.
        if let local=kitchen.ports.first(where:{available($0,for:id)}) {
            if let arrived=tables[local]?.item {
                let dish=recipe(for:arrived.food, prefer:prefer)
                let step=dish.flatMap{arrived.food.stage(for:$0)} ?? 1
                return next(.use(local),"Collect sky tray",max(0,step-1),dish)
            }
            if let out = parcel?.dock {
                return out==local ? next(.use(local),"Catch the tray") : handover(0)
            }
            if let remote=kitchen.ports.first(where:{$0 != local}), tables[remote]?.item != nil {
                return handover(0)
            }
        }

        var candidate:(Int,Int)?
        for n in stationCells where mate.tending != n && mate.focus != n {
            if let item=tables[n]?.item,let progress=item.food.stage(for:goal),
               progress > (candidate?.1 ?? 0),available(n,for:id) {
                candidate=(n,progress)
            }
        }
        if let (station,step)=candidate {
            return next(.use(station),tables[station]?.busy==true ? "Finish prep":"Pick up \(goal.title.lowercased())",step-1)
        }
        for n in stationCells where tables[n]?.burnt == true && available(n,for:id) {
            return next(.use(n),"Pick up burnt batch")
        }
        if isTeam && kitchen.bridge {
            // Claim finished work before starting another order. Each
            // player can have a different ticket selected on their phone.
            for ticket in queue {
                for cell in stationCells where cell != mate.focus && cell != mate.tending {
                    guard let batch=tables[cell]?.item?.food,let step=batch.stage(for:ticket.dish),
                          available(cell,for:id) else {continue}
                    return next(.use(cell),"Pick up \(ticket.dish.title.lowercased())",step-1,ticket.dish)
                }
            }
            let batches=stationCells.compactMap{tables[$0]?.item?.food} +
                [mate.hand?.food,parcel?.tray.food].compactMap{$0}
            for dish in [goal]+queue.map(\.dish).filter({$0 != goal}) {
                let first=dish.method[0]
                guard let origin=nearest(first,to:id) else {continue}
                let ordered=queue.filter{$0.dish==dish}.count
                let made=batches.filter{$0.stage(for:dish) != nil}.count
                guard made<ordered else {continue}
                // Keep the return lane open when a plate on the far
                // roof still needs the bell on this side.
                if nearest(.bell,to:id) != nil,
                   dish.method.contains(where:{nearest($0,to:id,empty:false)==nil}),
                   batches.contains(where:{batch in queue.contains(where:{batch.stage(for:$0.dish) != nil})}) {
                    continue
                }
                return next(.use(origin),actionName(first),0,dish)
            }
            return handover(0)
        }
        if let origin=nearest(goal.method[0],to:id) {
            return next(.use(origin),actionName(goal.method[0]))
        }
        return handover(0)
    }

    func actionName(_ work:Worktop) -> String {
        switch work {
        case .tool(let machine):
            switch machine {
            case .oven: "Use the oven"
            case .press: "Use the blender"
            case .board: "Chop on the board"
            case .kettle: "Use the kettle"
            case .mixer: "Use the mixer"
            }
        case .crate(let kind): "Get \(kind.label.lowercased())"
        case .bell: "Ring the bell"
        case .compost: "Compost the batch"
        case .counter: "Set down here"
        case .skyTray: "Send across"
        }
    }

    @discardableResult
    mutating func followHint() -> Bool {
        switch hint(for:chosen).task {
        case .use(let station): return send(.station(station))
        case .change(let next): choose(next); return true
        case .wait,.moving,.rest: return false
        }
    }
}

