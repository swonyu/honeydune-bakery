import Foundation
import Observation
import simd
import SwiftUI
import UIKit

enum ServicePage: Equatable {
    case ready, run, pause, recipeBook, map, result, lobby, pairing, teamWait, lost
}

struct ServiceHUD: Equatable {
    struct Marker: Equatable, Identifiable {
        let id:Int
        let center:V3
        let title:String
        let subtext:String
        let ready:Bool
        let hot:Bool
        let tall:Bool
    }

    let chosen:Int
    let spot:[TilePoint]
    let chefs:[String]
    let items:[Parcel?]
    let dash:[Int]
    let operations:[String]
    let route:Int
    let served:Int
    let remaining:Int
    let intro:Bool
    let score:Int
    let chain:Int
    let bestChain:Int
    let orders:[Ticket]
    let focus:Int?
    let hint:RecipeHint
    let message:String?
    let delivered:String?
    let warning:String?
    let markers:[Marker]
    let next:Worktop?
    let orderGoal:Int
    let success:Int

    init(_ run:Shift, gentle:Bool) {
        chosen=run.chosen
        spot=run.chefs.map(\.spot)
        items=run.chefs.map{$0.hand?.food}
        chefs=run.chefs.map{$0.role.name}
        dash=run.chefs.map{$0.cooldown}
        operations=run.chefs.map { chef in
            if let tending=chef.tending, let station=run.tables[tending] {
                return station.busy ? "Wait" : "Pick up"
            }
            guard let at=run.closestStation(for:chef.index),let surface=run.tables[at] else {return "Use"}
            switch surface.kind {
            case .tool(let device):
                if surface.item != nil {
                    if run.chefs[1-chef.index].tending==at {return "Busy"}
                    if chef.hand != nil {return "Use"}
                    return surface.busy ? "Tend":"Pick up"
                }
                return chef.hand?.food.advance(at:surface.kind) == nil ? "Use":device.verb
            case .crate:
                if chef.hand == nil {return "Take"}
                return chef.hand?.food.advance(at:surface.kind) == nil ? "Use":"Add"
            case .compost:return chef.hand==nil ? "Use":"Clear"
            case .bell:return chef.hand?.food.finished==nil ? "Use":"Serve"
            case .counter:
                if surface.item != nil {return chef.hand==nil ? "Take":"Trade"}
                return chef.hand==nil ? "Use":"Place"
            case .skyTray:
                if surface.item != nil {return "Take"}
                return chef.hand==nil ? "Use":"Send"
            }
        }
        route=run.selected.line.count
        served=run.completed
        remaining=run.seconds
        intro=run.intro
        score=run.points
        chain=run.streak
        bestChain=run.bestStreak
        orders=run.queue
        focus=run.activeOrder?.id
        hint=run.hint(for:run.chosen)
        message=run.helpTicks>0 ? run.help:nil
        if let last=run.lastDelivery,run.ticks-last.tick<71 {
            delivered=last.linked ? "Teamwork  +\(last.points)" : "+\(last.points)"
        } else {delivered=nil}
        if run.warnings {warning="Crates moving"}
        else if run.aboutToSteam {warning="Steam coming"}
        else {warning=nil}
        next=hint.tile.flatMap{run.tables[$0]?.kind}
        markers=run.stationCells.compactMap { cell in
            guard let table=run.tables[cell] else { return nil }
            var text=""
            if table.burnt { text="Burnt" }
            else if table.busy {text="Cooking"}
            else if let food=table.item?.food { text=food.title }
            let center=KitchenFloor.position(run,cell,gentle:gentle).move(0,table.machine != nil ? 0.604:0.526,0).origin
            return Marker(id:cell,center:center,title:table.kind.title,subtext:text,
                          ready:table.machine != nil && table.ready,
                          hot:table.hot && table.waiting >= Shift.scorchDelay-230,
                          tall:table.machine != nil)
        }
        success=run.stars
        orderGoal=run.kitchen.goals[min(2,run.stars)]
    }
}

@MainActor @Observable
final class RushDirector {
    let desk:Counter
    private(set) var page:ServicePage = .ready
    private(set) var kitchen:Kitchen
    var style:ShiftStyle = .rush
    private(set) var team:TeamDisplay?
    private(set) var linkID:UUID?
    var signalsOpen=false
    private(set) var returning=false
    private(set) var lostBookmark=false
    @ObservationIgnored private var recording:SoloRecording?
    @ObservationIgnored private var nextSave=0
    @ObservationIgnored private var link:TeamLink?
    private(set) var hud:ServiceHUD
    private(set) var settlement:KitchenReceipt?
    private(set) var plannedAd=false
    private(set) var bonusIssue:VideoResult?
    private(set) var best=false
    private(set) var milestone:String?
    var album:District?
    private(set) var locked=false
    var notice:String?
    var launchError:String?
    var mapArea:District = .palm
    @ObservationIgnored private(set) var run:Shift
    @ObservationIgnored private var background=Clay()
    @ObservationIgnored private var nextUpdate=0
    @ObservationIgnored private var ticketNumber:Int
    @ObservationIgnored private var lastMenu=ServicePage.ready
    @ObservationIgnored private var burst:[Confetti] = []
    @ObservationIgnored var gentle:Bool
    @ObservationIgnored private var dailyKey=0
    @ObservationIgnored private var pendingReceipt:KitchenReceipt?

    init(_ desk:Counter) {
        self.desk=desk
        let target=ServiceBook.kitchen(desk.game.career.latest)
        kitchen=target
        run=Shift(kitchen:target,tutorial:desk.game.career.finished==0)
        gentle=desk.prefs.gentleMotion || UIAccessibility.isReduceMotionEnabled
        hud=ServiceHUD(run,gentle:gentle)
        ticketNumber=desk.game.career.finished+1
        mapArea=target.district
        KitchenFloor.set(&background,kitchen:target)
        if desk.onlineEntrance && TeamLobby.available {page = .lobby}
        else {restoreShift()}
    }

    var canKeepShift:Bool {
        page == .pause && recording?.full == false && run.ticks<=SoloRecording.maxTicks
    }

    private func restoreShift() {
        guard let bookmark=desk.savedShift else {return}
        guard let (state,tape)=bookmark.restore() else {
            lostBookmark=true
            return
        }
        kitchen=state.kitchen
        style=state.style
        dailyKey=bookmark.day ?? 0
        mapArea=kitchen.district
        run=state
        recording=tape
        hud=ServiceHUD(run,gentle:gentle)
        nextUpdate=run.ticks+1
        nextSave=run.ticks+600
        ticketNumber=desk.game.career.finished+1
        background.clear()
        KitchenFloor.set(&background,kitchen:kitchen)
        desk.lanternShift=kitchen.night
        returning=true
        page = .pause
    }

    func dismissLostBookmark() {
        lostBookmark=false
        desk.keepShift(nil)
    }

    func saveForLater() {
        guard canKeepShift,desk.diskStatus == .clean,!desk.pass.busy,
              let snapshot=recording?.save(run) else {return}
        desk.keepShift(snapshot)
        if desk.diskStatus == .clean {leave()}
    }

    private func bookmark() {
        guard let recording, !run.ended else {return}
        nextSave=run.ticks+600
        // A long first lesson can outlive the bounded replay. Keep the
        // last valid checkpoint until completion or an explicit discard.
        if let checkpoint=recording.save(run) {desk.keepShift(checkpoint)}
    }

    var guidance:Bool { desk.prefs.kitchenGuides != false || run.intro || UIAccessibility.isVoiceOverRunning }
    var ready:Bool {page == .ready}
    var playing:Bool {page == .run}
    var latest:Int {desk.game.career.latest}
    var haveBonus:Bool {
        guard team == nil,desk.diskStatus == .clean,let receipt=settlement,receipt.tips>0 else {return false}
        return desk.game.rush?.last == receipt && (desk.adFree || desk.ads.hasReward)
    }
    var bonusGranted:Bool {
        guard let receipt=settlement,let last=desk.game.rush?.last else {return false}
        return receipt.id==last.id && last.extra
    }
    var canAdvance:Bool {
        team == nil && style == .rush && settlement != nil && hud.success>0 && kitchen.id<ServiceBook.all.count
    }
    var endsWithAd:Bool {
        guard team==nil,plannedAd,!desk.adFree,let receipt=settlement,!bonusGranted else { return false }
        return desk.ads.readyBetweenKitchens(receipt)
    }

    func isOpen(_ level:Int) -> Bool {desk.game.career.allows(level)}

    /// Called only by the confirmation alert. Navigation, including a
    /// renderer failure, must never discard the last playable checkpoint.
    func quitShift() {
        guard page == .pause,link == nil,!locked,!desk.ads.takingOver,
              desk.diskStatus == .clean,!desk.pass.busy else {return}
        if recording != nil {desk.keepShift(nil)}
        leave()
    }

    func leave() {
        guard !locked,!desk.ads.takingOver,desk.diskStatus == .clean,!desk.pass.busy else {return}
        stopMatching()
        desk.go(.marina)
    }

    func change(to level:Int,style:ShiftStyle = .rush) {
        guard link==nil,!locked, isOpen(level) || style == .daily else {return}
        self.style=style
        kitchen=ServiceBook.kitchen(level)
        mapArea=kitchen.district
        page = .ready
        reset()
        desk.feedback(.flip)
    }

    func daily() {
        dailyKey=RushLedger.dateKey()
        change(to:RushLedger.dailyKitchen(on:dailyKey),style:.daily)
    }

    private func reset() {
        returning=false
        recording=nil
        if style == .daily { dailyKey=RushLedger.dateKey() }
        if style == .daily && RushLedger.dailyKitchen(on:dailyKey) != kitchen.id {
            kitchen=ServiceBook.kitchen(RushLedger.dailyKitchen(on:dailyKey))
        }
        let tutorial=kitchen.id == 1 && desk.game.career.record(1).shifts==0
        run=Shift(kitchen:kitchen,style:style,seed:style == .daily ? dailyKey:0,tutorial:tutorial)
        hud=ServiceHUD(run,gentle:gentle)
        nextUpdate=0
        ticketNumber=desk.game.career.finished+1
        settlement=nil
        pendingReceipt=nil
        best=false
        milestone=nil
        notice=nil
        plannedAd=false
        bonusIssue=nil
        burst.removeAll(keepingCapacity:true)
        background.clear()
        KitchenFloor.set(&background,kitchen:kitchen)
        desk.lanternShift=kitchen.night
        desk.ads.refresh()
    }

    func start() {
        guard link==nil,!locked,desk.diskStatus == .clean,!desk.ads.takingOver,
              isOpen(kitchen.id) || style == .daily else { return }
        if desk.savedShift != nil {
            desk.keepShift(nil)
            guard desk.diskStatus == .clean else {return}
        }
        reset()
        if style != .practice {recording=SoloRecording(run)}
        nextSave=600
        desk.feedback(.order)
        page = .run
    }

    func pause() {
        if let link {
            guard playing || team?.phase == .countdown else {return}
            link.hold(true)
            syncTeam(force:true)
            return
        }
        guard playing else {return}
        performSolo(.release)
        page = .pause
        bookmark()
        desk.feedback(.tap)
    }

    func resume() {
        guard (page == .pause || page == .teamWait),desk.diskStatus == .clean,
              desk.page==nil,!desk.ads.takingOver else {return}
        if let link {link.hold(false);syncTeam(force:true);return}
        returning=false
        page = .run
        desk.feedback(.tap)
    }

    func showRecords() {
        guard page == .map else {return}
        let last=desk.game.career.cleared/6
        album=District(rawValue:max(0,last-1)) ?? .palm
        desk.feedback(.flip)
    }

    func showMap() {
        guard link==nil,!locked else {return}
        mapArea=kitchen.district
        album=nil
        lastMenu = page
        page = .map
        desk.feedback(.flip)
    }

    func showRecipes() {
        guard link==nil else {return}
        if playing { pause() }
        lastMenu = page
        page = .recipeBook
        desk.feedback(.flip)
    }

    func closeDetail() {
        if page == .map || page == .recipeBook {
            if album != nil {album=nil} else {page = lastMenu}
            desk.feedback(.flip)
        }
    }

    private func performSolo(_ action:SoloAction) {
        if recording != nil {recording?.perform(action,on:&run)}
        else {action.perform(on:&run)}
    }

    func action(_ command:Command) {
        guard playing else {return}
        // A tap can arrive just as the chef starts cooking. Don't cancel a
        // queued serving route while there's nowhere to dash.
        if case .dash=command,run.selected.tending != nil {return}
        if let link {
            link.command(command)
            if case .stick=command {return}
            syncTeam(force:true)
            return
        }
        performSolo(.work(command))
        if case .stick=command {return}
        catchUp()
    }

    func toggleChef() {
        guard link==nil,playing else {return}
        performSolo(.choose(1-run.chosen))
        desk.feedback(.flip)
        catchUp()
    }

    func ticket(_ id:Int) {
        guard playing else {return}
        if let link {
            link.select(id)
            desk.feedback(.tap)
            syncTeam(force:true)
            return
        }
        performSolo(.select(id))
        desk.feedback(.tap)
        catchUp()
    }

    func nudge() {
        guard playing else {return}
        if link != nil {
            switch hud.hint.task {
            case .use(let cell):action(.station(cell));desk.feedback(.tap)
            case .change:signal(1)
            default:break
            }
            return
        }
        switch run.hint(for:run.chosen).task {
        case .use(let cell):performSolo(.work(.station(cell)));desk.feedback(.tap)
        case .change(let id):performSolo(.choose(id));desk.feedback(.flip)
        default:break
        }
        catchUp()
    }

    func touch(_ location:CGPoint, size:CGSize, camera:WorldCamera) {
        guard playing,size.width>0,size.height>0 else {return}
        let uv=V2(Float(location.x/size.width),Float(location.y/size.height))
        if let pick=KitchenFloor.chef(run,uv:uv,camera:camera),pick != run.chosen {
            if link==nil {toggleChef()} else {signalsOpen.toggle()}
        } else if let target=KitchenFloor.pick(run,uv:uv,camera:camera,gentle:gentle) {
            action(target)
        }
    }

    func retire() {
        guard page == .pause || page == .run,style == .practice else {return}
        run.finishPractice()
        catchUp()
    }

    func next(replay:Bool=false) {
        guard link==nil,page == .result,!locked,desk.diskStatus == .clean,!desk.ads.takingOver else {return}
        locked=true
        let done = { [weak self] in
            guard let self else {return}
            self.locked=false
            if !replay && self.canAdvance { self.change(to:self.kitchen.id+1) }
            else { self.start() }
        }
        if endsWithAd, let receipt=settlement {
            desk.ads.betweenKitchens(receipt:receipt,game:desk.game,then:done)
        } else {done()}
    }

    func doubleTips() {
        guard page == .result,!locked,!desk.ads.takingOver,haveBonus,let receipt=settlement else {return}
        locked=true
        bonusIssue=nil
        if desk.adFree {
            if desk.claimKitchen(receipt) {desk.feedback(.reward)}
            locked=false
            return
        }
        desk.ads.watch(game:desk.game,grant:{ [desk] in
            _=desk.claimKitchen(receipt)
        },completion:{[weak self] result in
            guard let self else {return}
            locked=false
            bonusIssue=result
            plannedAd=false
            if result == .earned && bonusGranted {desk.feedback(.reward)}
        })
    }

    private func closeShift() {
        guard page == .run || page == .pause else {return}
        page = .result
        if run.timed {
            let receipt=KitchenReceipt(id:ticketNumber,kitchen:kitchen.id,served:run.completed,score:run.points,
                                        chain:run.bestStreak,links:run.links,stars:run.stars,tips:run.earnings,
                                        daily:style == .daily ? dailyKey:nil,team:team == nil ? nil:true)
            let previous=desk.game.career
            best=run.points>0 && (style == .daily
                  ? previous.today?.date != dailyKey || (previous.today?.score ?? 0) < run.points
                  : previous.record(kitchen.id).score<run.points)
            if team != nil {best=run.points>(previous.teamRecord?.score ?? 0)}
            milestone=previous.milestone(for:receipt)
            pendingReceipt=receipt
            if desk.finishKitchen(receipt,played:run.elapsed/60) {
                recoverResult()
            } else if desk.diskStatus == .clean {
                pendingReceipt=nil
                notice="This shift was not credited. Your saved scores are unchanged."
            }
        }
        desk.feedback(run.stars>0 ? .trio:.end)
    }

    /// Saving can fail after the game credits an in-memory receipt.
    /// A retry only publishes that same receipt and never credits it again.
    func recoverResult() {
        guard desk.diskStatus == .clean, page == .result,
              let pending=pendingReceipt, pending==desk.game.rush?.last else {return}
        pendingReceipt=nil
        settlement=pending
        plannedAd=desk.ads.readyBetweenKitchens(pending)
    }

    private func catchUp(force:Bool=true) {
        let events=run.takeEvents()
        for signal in events {
            switch signal {
            case .collect:desk.feedback(.pickup)
            case .put:desk.feedback(.tap)
            case .ticket:desk.feedback(.order)
            case .cook(let cell):desk.feedback(run.tables[cell]?.machine?.hot==true ? .sizzle:.bake)
            case .tap:desk.feedback(.chop)
            case .ready:desk.feedback(.ready)
            case .missed(let dish):run.notify("\(dish.title) ticket expired.")
            case .smoke:break
            case .scorch:run.notify("A batch burnt. Take it to compost.");desk.feedback(.hurry)
            case .turn:desk.feedback(.flip)
            case .delivered(let id,_,_,let linked):
                desk.feedback(linked || run.streak>1 ? .chain:.serve)
                if !gentle {confetti(from:run.chefs[id].spot)}
            case .handoff,.dashing:desk.feedback(.dash)
            case .receive:desk.feedback(.caught)
            case .hurry:desk.feedback(.hurry)
            case .alert(let line):
                if UIAccessibility.isVoiceOverRunning {AccessibilityNotification.Announcement(line).post()}
            case .end:break
            }
        }
        if force || !events.isEmpty || run.ticks>=nextUpdate || !playing || run.ended {
            nextUpdate=run.ticks+6
            let next=ServiceHUD(run,gentle:gentle)
            if hud != next {hud=next}
        }
        if run.ended && (team==nil || team?.phase == .complete) {closeShift()}
    }

    func step(_ delta:TimeInterval) {
        guard link==nil,playing else {return}
        guard desk.diskStatus == .clean,desk.page==nil,!desk.ads.takingOver else {
            pause()
            return
        }
        run.advance(delta)
        catchUp(force:false)
        if playing && recording != nil && run.ticks>=nextSave {
            bookmark()
            if desk.diskStatus != .clean {pause()}
        }
    }

    func render(_ world:inout Clay,frame:StageFrame, center:Float, scale:Float) -> (WorldCamera,StageLighting) {
        gentle=frame.gentle
        step(frame.delta)
        for i in world.bins.indices {
            world.bins[i].append(contentsOf:background.bins[i])
        }
        let camera=KitchenFloor.camera(frame.aspect,center:center,scale:scale)
        let time:Float=playing || page == .pause ? Float(run.ticks)/60:frame.time
        let light=StageLighting(time:gentle ? 0:time,heading:-0.91,elevation:1.028,night:kitchen.night ? 1:0)
        let hint=playing && guidance ? hud.hint:nil
        KitchenFloor.life(&world,state:link?.engine.display ?? run,t:time,gentle:gentle,hint:hint)
        if !gentle {
            for fleck in burst { fleck.paint(&world,tick:run.ticks) }
        }
        return (camera,light)
    }

    private struct Confetti {
        let origin:V3
        let launch:V3
        let tint:Int
        let start:Int

        func paint(_ world:inout Clay,tick:Int) {
            let t=Float(tick-start)/60
            guard t>=0,t<0.86 else {return}
            let pos=origin+launch*t-V3(0,7.215*t*t,0)
            if pos.y>=0 {
                world.block(Pose(pos).yaw(8.35*t).roll(12.7*t+launch.x),0.086,0.132,0.033,0.012,tint,.glow)
            }
        }
    }
    private func confetti(from spot:TilePoint) {
        burst.removeAll {run.ticks-$0.start>53}
        for i in 0..<22 {
            let n=Float(i)
            let angle=n*2.399963
            let speed=1.309+1.744*abs(sin(n*4.891))
            let vector=V3(speed*cos(angle),2.831+1.975*abs(sin(n)),speed*sin(angle))
            let ink=[0xffc920,0xf45c47,0x36d9b5,0xfff5c2,0x8b6bff][i%5]
            burst.append(Confetti(origin:V3(spot.x,0.91,spot.y),launch:vector,tint:ink,start:run.ticks))
        }
    }
}


extension RushDirector {
    func attachIfMatched() {
        guard page == .lobby,link==nil,let pipe=desk.lobby.pull() else {return}
        bind(pipe)
    }

    func bind(_ pipe:any RushTransport) {
        guard desk.area == .kitchen,link==nil else {pipe.disconnect();return}
        let new=TeamLink(pipe:pipe,latest:latest)
        link=new
        linkID=new.id
        team=TeamDisplay(new.engine)
        page = .pairing
        notice=nil
        desk.feedback(.flip)
    }

    func stopMatching() {
        link?.close()
        link=nil
        team=nil
        linkID=nil
        signalsOpen=false
        desk.lobby.cancel()
    }

    func newSearch() {
        stopMatching()
        page = .lobby
        desk.feedback(.tap)
    }

    func solo() {
        stopMatching()
        change(to:latest)
        restoreShift()
    }

    func teamReady() {
        guard let link,desk.diskStatus == .clean else {return}
        link.ready()
        desk.feedback(.ready)
        syncTeam(force:true)
    }

    func teamReplay() {
        guard let link,desk.diskStatus == .clean,team?.canRepeat==true else {return}
        link.playAgain()
        desk.feedback(.flip)
        syncTeam(force:true)
    }

    func signal(_ index:Int) {
        guard let link,playing else {return}
        if link.engine.signalAvailable {
            link.signal(index)
            desk.feedback(.tap)
        }
        signalsOpen=false
    }

    func updateOnline(_ elapsed:TimeInterval) {
        guard let link else {return}
        link.update(elapsed)
        syncTeam()
    }

    /// Network deadlines keep running on the result and wait screens too.
    /// Scene changes never grant an extra copy of a reward or resume play.
    func runOnline(id:UUID) async {
        var last=CACurrentMediaTime()
        while !Task.isCancelled && linkID==id {
            guard link != nil,team?.left != true else {return}
            let now=CACurrentMediaTime()
            updateOnline(now-last)
            last=now
            let hot=playing || team?.phase == .countdown
            do {try await Task.sleep(for:.milliseconds(hot ? 15:45))} catch {return}
        }
    }

    private func syncTeam(force:Bool=false) {
        guard let link else {return}
        let previous=team
        let state=TeamDisplay(link.engine)
        if state != previous {
            team=state
            if let id=state.signal,state.signal != previous?.signal {
                desk.feedback(.tap)
                if UIAccessibility.isVoiceOverRunning {
                    AccessibilityNotification.Announcement("\(state.friend) says \(TeamDisplay.signals[id])").post()
                }
            }
        }
        if previous?.round != state.round || (previous?.phase == .joining && state.phase != .joining) {
            style = .rush
            kitchen=link.engine.live.kitchen
            mapArea=kitchen.district
            reset()
            run=link.engine.live
            hud=ServiceHUD(run,gentle:gentle)
        }
        switch state.phase {
        case .joining,.briefing:
            if page != .pairing {page = .pairing}
        case .countdown:
            if page != .teamWait {page = .teamWait}
            if previous?.count != state.count,!state.held,!state.takingBreak {desk.feedback(.tap)}
        case .cooking:
            if link.engine.paused {
                if page != .teamWait {signalsOpen=false;page = .teamWait}
            } else if page != .run {
                signalsOpen=false
                page = .run
                desk.feedback(.order)
            }
            run=link.engine.live
            run.events=link.takeEvents()
            if !link.engine.paused || force {catchUp(force:force)}
        case .checking:
            if page != .teamWait {page = .teamWait}
        case .complete:
            guard page != .result else {return}
            run=link.engine.live
            run.events=link.takeEvents()
            page = .run
            catchUp()
        case .stopped(let issue):
            notice=issue.explanation
            signalsOpen=false
            page = .lost
        }
    }
}
