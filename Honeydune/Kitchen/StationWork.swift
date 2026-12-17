import Foundation
import simd

extension Shift {
    /// Only callers inside interaction reach get here. All transactions move
    /// the single platter, with no hidden stock or silent overwrites.
    @discardableResult
    mutating func use(_ cell:Int, by id:Int) -> Bool {
        guard let counter=tables[cell], parcel?.receiver != id else {return false}
        let held=chefs[id].hand
        switch counter.kind {
        case .bell:
            let before=completed
            serve(id,at:cell)
            return completed>before
        case .compost:
            guard held != nil else {notify(id, "Bring a batch here to clear it.");return false}
            chefs[id].hand=nil
            tables[cell]?.spring=19
            emit(.put(cell))
        case .crate(let ingredient):
            if var tray=held {
                if let next=tray.food.advance(at:counter.kind) {
                    tray.food=next
                    chefs[id].take(tray)
                    tables[cell]?.spring=18
                    emit(.collect(id,next))
                } else if tray.food == .raw(ingredient) {
                    notify(id, "You already have \(ingredient.label.lowercased()).")
                    return false
                } else {
                    explain(tray.food,for:id)
                    return false
                }
            } else {
                chefs[id].take(Platter(food:.raw(ingredient)))
                tables[cell]?.spring=18
                emit(.collect(id,.raw(ingredient)))
            }
        case .tool(let machine):
            if let item=counter.item {
                if let held {
                    if item.food == .burnt {
                        notify(id, "Empty your hands to clear the burnt batch.")
                    } else {
                        notify(id, "Set down your \(held.food.title.lowercased()) first.")
                    }
                    return false
                }
                if chefs[1-id].tending==cell {
                    notify(id, "\(chefs[1-id].role.name) is on it.")
                    return false
                }
                if counter.ready {
                    gather(at:cell,by:id)
                } else {
                    chefs[id].tending=cell
                }
            } else {
                guard var tray=held else {
                    let choices = kitchen.menu.filter { $0.method.contains(counter.kind) }
                    if let dish=choices.first {
                        notify(id, "Start with \(dish.prep.label.lowercased()).")
                    } else { notify(id, "Bring ingredients to the \(machine.label.lowercased()).") }
                    return false
                }
                guard let result=tray.food.advance(at:counter.kind) else { explain(tray.food,for:id);return false }
                if case .filling(let dish)=result, !kitchen.menu.contains(dish) {
                    notify(id, "Use the blender for berry milk.")
                    return false
                }
                tray.food=result
                tray.prepared(by:id)
                tables[cell]?.item=tray
                tables[cell]?.remaining=machine.ticks
                tables[cell]?.waiting=0
                tables[cell]?.spring=14
                chefs[id].hand=nil
                chefs[id].tending=cell
                emit(.cook(cell))
            }
        case .counter:
            if let item=counter.item {
                tables[cell]?.item=held
                chefs[id].take(item)
                emit(.collect(id,item.food))
            } else if let held {
                tables[cell]?.item=held
                chefs[id].hand=nil
                emit(.put(cell))
            } else {
                notify(id, "Leave a spare plate here.")
                return false
            }
            tables[cell]?.spring=9
        case .skyTray:
            if counter.item != nil {
                guard held==nil else { notify(id, "Clear your hands to collect the tray.");return false }
                gather(at:cell,by:id)
            } else if let held {
                return launch(held,from:cell,by:id)
            } else if let package=parcel,package.dock==cell {
                chefs[id].tending=cell
            } else {
                notify(id, "Bring food here to send it across.")
                return false
            }
        }
        return true
    }

    mutating func explain(_ food:Parcel,for id:Int) {
        if food == .burnt { notify(id, "Take the burnt batch to compost."); return }
        if let target=food.destinations.first(where:{work in tables.contains{$0?.kind==work}}) {
            if target == .bell { notify(id, "Bring the plate to the bell.") }
            else { notify(id, "\(food.title) goes to the \(target.title.lowercased()).") }
        } else { notify(id, "No use for this batch. Try compost.") }
    }

    mutating func gather(at cell:Int,by id:Int) {
        guard let tray=tables[cell]?.item,chefs[id].hand==nil else {return}
        tables[cell]?.item=nil
        tables[cell]?.waiting=0
        tables[cell]?.remaining=0
        tables[cell]?.spring=14
        chefs[id].tending=nil
        chefs[id].take(tray)
        emit(.collect(id,tray.food))
    }

    mutating func updateTables() {
        for cell in stationCells {
            guard let table=tables[cell] else {continue}
            if table.spring>0 { tables[cell]?.spring=table.spring-1 }
            guard table.item != nil else {continue}
            let worker=chefs[0].tending == cell ? 0 : (chefs[1].tending == cell ? 1 : nil)
            if let machine=table.machine,table.remaining>0 {
                if machine.needsChef && worker==nil { continue }
                tables[cell]?.remaining=table.remaining-1
                if machine == .board && table.remaining%19==1 { emit(.tap(cell)) }
                if table.remaining==1 {
                    // The first tutorial bake is untimed. Later batches always
                    // cost time, including food left on a spare counter.
                    if intro { intro=false }
                    tables[cell]?.spring=18
                    emit(.ready(cell))
                }
            } else if table.hot && runningClock {
                tables[cell]?.waiting=table.waiting+1
                if table.waiting+1>=Self.scorchDelay {
                    tables[cell]?.item?.food = .burnt
                    spoiled+=1
                    streak=0
                    chainTimer=0
                    emit(.scorch(cell))
                }
            }
            if let worker,tables[cell]?.ready==true {
                gather(at:cell,by:worker)
            }
        }
    }

    @discardableResult
    mutating func pass(from id:Int) -> Bool {
        guard let tray=chefs[id].hand else { notify(id, "Pick up food before you pass.");return false }
        guard parcel==nil else { notify(id, "A tray is already in the air.");return false }
        let mate=chefs[1-id]
        guard mate.hand==nil, mate.tending==nil else {
            notify(id, "\(mate.role.name) needs free hands.")
            return false
        }
        let dist=simd_distance(chefs[id].spot,mate.spot)
        guard dist <= 3.86 else {
            notify(id, "Move within four tiles of \(mate.role.name).")
            return false
        }
        if kitchen.bridge {
            guard kitchen.floor.route(from:chefs[id].spot,to:[FloorPlan.cell(mate.spot) ?? -1]) != nil else {
                notify(id, "Use the sky tray to cross the water.")
                return false
            }
        }
        let time=max(13,Int(8.5*dist))
        parcel=Transfer(tray:tray,start:chefs[id].spot,end:mate.spot,source:id,receiver:1-id,dock:nil,left:time,ticks:time)
        chefs[id].stop()
        chefs[id].hand=nil
        chefs[id].toss=18
        handoffs+=1
        emit(.handoff(id))
        return true
    }

    private mutating func launch(_ tray:Platter,from cell:Int,by id:Int)->Bool {
        guard parcel==nil, let other=kitchen.ports.first(where:{$0 != cell}) else {
            notify(id, "Wait for the sky tray to land.")
            return false
        }
        guard tables[other]?.item == nil else {
            notify(id, "Clear the landing pad on the other roof.")
            return false
        }
        parcel=Transfer(tray:tray,start:FloorPlan.center(cell),end:FloorPlan.center(other),
                        source:id,receiver:nil,dock:other,left:Self.coast,ticks:Self.coast)
        chefs[id].hand=nil
        chefs[id].toss=22
        tables[cell]?.spring=20
        handoffs+=1
        emit(.handoff(id))
        return true
    }

    mutating func moveTransfer() {
        guard var transfer=parcel else { return }
        if let receiver=transfer.receiver { transfer.end=chefs[receiver].spot }
        transfer.left-=1
        if transfer.left>0 { parcel=transfer;return }
        if let id=transfer.receiver {
            // The receiving hand is reserved in use(_:by:) during flight.
            chefs[id].take(transfer.tray)
            emit(.receive(id))
        } else if let dock=transfer.dock {
            tables[dock]?.item=transfer.tray
            tables[dock]?.spring=17
            emit(.receive(1-transfer.source))
        }
        parcel=nil
    }
}

