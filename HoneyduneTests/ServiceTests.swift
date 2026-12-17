import XCTest
@testable import Honeydune

final class ServiceTests:XCTestCase {
    @MainActor private func fresh() throws -> (SaveGame,Counter,RushDirector) {
        let folder=FileManager.default.temporaryDirectory.appending(path:"Rush-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        addTeardownBlock {try? FileManager.default.removeItem(at:folder)}
        let disk=SaveGame(folder:folder)
        let desk=Counter(file:disk)
        desk.prefs.effects=false
        desk.prefs.haptics=false
        desk.prefs.music=false
        desk.go(.kitchen)
        desk.save()
        XCTAssertEqual(desk.diskStatus,.clean)
        let d=RushDirector(desk)
        return (disk,desk,d)
    }

    @MainActor private func blockNext(_ disk:SaveGame) throws -> URL {
        let next=disk.url((disk.load(now:Counter.now).0.revision+1)%2)
        if FileManager.default.fileExists(atPath:next.path) {try FileManager.default.removeItem(at:next)}
        try FileManager.default.createDirectory(at:next,withIntermediateDirectories:false)
        return next
    }

    @MainActor private func play(_ d:RushDirector,limit:Int=166) {
        for _ in 0..<limit {
            if !d.playing { return }
            d.nudge()
            d.step(1)
        }
    }

    @MainActor func testDashAsOvenStartsKeepsTheQueuedBell() throws {
        let (_,_,d)=try fresh()
        d.start()
        for target in [21,27,3] {d.action(.station(target))}
        for _ in 0..<300 where d.run.selected.tending==nil {d.step(1.0/60)}
        XCTAssertEqual(d.run.selected.tending,27)
        XCTAssertEqual(d.run.selected.line,[3])
        d.action(.dash)
        XCTAssertEqual(d.run.selected.tending,27)
        XCTAssertEqual(d.run.selected.line,[3])
        for _ in 0..<500 where d.run.completed==0 {d.step(1.0/60)}
        XCTAssertEqual(d.run.completed,1)
    }

    @MainActor func testFailedResultWriteRetainsReceiptAndRecoversOnce() throws {
        let (disk,desk,d)=try fresh()
        d.start()
        let original=desk.game.coins
        // Progress now autosaves inside each shift. Block precisely the
        // final receipt transaction, after the latest bookmark.
        for _ in 0..<145 where d.playing && d.run.seconds>1 {
            d.nudge()
            d.step(1)
        }
        XCTAssertTrue(d.playing)
        XCTAssertEqual(d.run.seconds,1)
        let obstacle=try blockNext(disk)
        play(d)
        XCTAssertEqual(d.page,.result)
        XCTAssertEqual(desk.diskStatus,.unavailable)
        XCTAssertTrue(desk.unsavedKitchen)
        XCTAssertNil(d.settlement)
        let receipt=try XCTUnwrap(desk.game.rush?.last)
        XCTAssertGreaterThan(receipt.tips,0)
        XCTAssertEqual(desk.game.coins,original+receipt.tips)
        d.recoverResult()
        XCTAssertNil(d.settlement)
        try FileManager.default.removeItem(at:obstacle)
        desk.retryStorage()
        d.recoverResult()
        d.recoverResult()
        XCTAssertEqual(desk.diskStatus,.clean)
        XCTAssertEqual(desk.area,.kitchen)
        XCTAssertEqual(d.settlement,receipt)
        XCTAssertTrue(d.canAdvance)
        XCTAssertEqual(desk.game.coins,original+receipt.tips)
        XCTAssertEqual(Counter(file:disk).game.career.last,receipt)
        XCTAssertTrue(desk.claimKitchen(receipt))
        XCTAssertFalse(desk.claimKitchen(receipt))
        XCTAssertTrue(d.bonusGranted)
        XCTAssertEqual(Counter(file:disk).game.coins,original+receipt.tips*2)
    }

    @MainActor func testFileUnavailablePausesCookingAndRetryKeepsActiveDish() throws {
        let (disk,desk,d)=try fresh()
        d.start()
        d.nudge()
        d.step(1)
        d.step(1)
        XCTAssertEqual(d.hud.items[0],.raw(.dough))
        d.nudge()
        d.step(1)
        let before=d.run.ticks
        let obstacle=try blockNext(disk)
        desk.save()
        d.step(0.25)
        XCTAssertEqual(d.page,.pause)
        XCTAssertEqual(d.run.ticks,before)
        desk.retryStorage()
        XCTAssertEqual(desk.diskStatus,.unavailable)
        try FileManager.default.removeItem(at:obstacle)
        desk.retryStorage()
        XCTAssertEqual(desk.diskStatus,.clean)
        XCTAssertEqual(d.page,.pause)
        XCTAssertEqual(d.run.ticks,before)
        d.resume()
        play(d,limit:10)
        XCTAssertGreaterThan(d.hud.served,0)
    }

    @MainActor func testRetryAndNextKeepDistinctDestinations() throws {
        let (_,desk,d)=try fresh()
        d.start()
        play(d)
        let receipt=try XCTUnwrap(d.settlement)
        XCTAssertGreaterThan(receipt.stars,0)
        d.next(replay:true)
        XCTAssertEqual(d.page,.run)
        XCTAssertEqual(d.kitchen.id,1)
        d.next()
        XCTAssertEqual(d.page,.run)
        play(d)
        XCTAssertEqual(d.settlement?.id,2)
        d.next()
        XCTAssertEqual(d.page,.ready)
        XCTAssertEqual(d.kitchen.id,2)
        XCTAssertEqual(desk.game.career.finished,2)
        XCTAssertNil(d.settlement)
    }

    @MainActor func testPracticeResultHasNoCashNoStarsAndCannotAdvance() throws {
        let (_,desk,d)=try fresh()
        let before=desk.game
        d.style = .practice
        d.start()
        play(d,limit:50)
        XCTAssertGreaterThan(d.hud.served,0)
        d.pause()
        d.retire()
        XCTAssertEqual(d.page,.result)
        XCTAssertNil(d.settlement)
        XCTAssertFalse(d.haveBonus)
        XCTAssertFalse(d.canAdvance)
        XCTAssertEqual(desk.game,before)
        d.change(to:3)
        XCTAssertEqual(d.kitchen.id,1)
    }

    @MainActor func testChefSwitchHandsOffTheRouteWithoutMovingUnselectedChefByStick() throws {
        let (_,_,d)=try fresh()
        d.start()
        d.action(.station(21))
        d.action(.station(27))
        d.action(.station(3))
        d.toggleChef()
        d.action(.stick(.init(1,0)))
        d.step(0.25)
        d.toggleChef()
        XCTAssertEqual(d.run.chefs[1].stick,.zero)
        for _ in 0..<11 { d.step(1) }
        XCTAssertEqual(d.hud.served,1)
        XCTAssertEqual(d.run.chosen,0)
        XCTAssertEqual(d.hud.operations[0],"Use")
    }

    func testBreakCounterDoesNotRepeatOrDoubleCountFinishedShift() {
        func receipt(_ n:Int,stars:Int=1) -> KitchenReceipt {
            .init(id:n,kitchen:n,served:5,score:570,chain:3,links:0,stars:stars,tips:44,daily:nil)
        }
        var breaks=RushBreaks()
        breaks.completed(receipt(1),played:72)
        breaks.completed(receipt(1),played:72)
        XCTAssertFalse(breaks.allows(receipt(1)))
        breaks.completed(receipt(2),played:75)
        XCTAssertTrue(breaks.allows(receipt(2)))
        XCTAssertFalse(breaks.allows(receipt(1)))
        var doubled=receipt(2)
        doubled.extra=true
        XCTAssertFalse(breaks.allows(doubled))
        breaks.shown()
        breaks.completed(receipt(2),played:120)
        XCTAssertEqual(breaks.rounds,0)
        breaks.completed(receipt(3),played:120)
        XCTAssertFalse(breaks.allows(receipt(3)))
        breaks.completed(receipt(4,stars:0),played:120)
        XCTAssertFalse(breaks.allows(receipt(4,stars:0)))
        breaks.completed(receipt(5),played:120)
        XCTAssertTrue(breaks.allows(receipt(5)))
    }
}
