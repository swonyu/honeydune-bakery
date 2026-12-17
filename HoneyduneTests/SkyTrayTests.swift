import XCTest
@testable import Honeydune

final class SkyTrayTests:XCTestCase {
    func testIncomingCreamLeavesRoomForTheFinishedBun() throws {
        let key=(200100 ^ (200100+27*304))+1
        var s=Shift(kitchen:ServiceBook.kitchen(27),seed:key,team:true)
        XCTAssertEqual(s.queue.first?.dish,.bun)
        s.chefs[0].hand=Platter(food:.plate(.bun),hands:1)
        s.tables[30]?.item=Platter(food:.raw(.cream),hands:2)
        let rest=s.hint(for:0)
        XCTAssertEqual(rest.task,.use(2))
        XCTAssertTrue(s.send(.station(2),as:0))
        for _ in 0..<240 where s.chefs[0].hand != nil {s.step()}
        XCTAssertEqual(s.tables[2]?.item?.food,.plate(.bun))
        XCTAssertEqual(s.hint(for:0).task,.use(30))
        XCTAssertTrue(s.send(.station(30),as:0))
        for _ in 0..<240 where s.chefs[0].hand==nil {s.step()}
        XCTAssertEqual(s.chefs[0].hand?.food,.raw(.cream))
        XCTAssertNil(s.tables[30]?.item)
        XCTAssertEqual(s.hint(for:0).task,.use(44))
        XCTAssertNotEqual(s.hint(for:1).task,.use(55))
    }

    func testMilkAndTartDoNotBounceTheSameBerriesBetweenDocks() throws {
        var s=Shift(kitchen:ServiceBook.kitchen(15),team:true)
        for _ in 0..<(8*60) {s.step()}
        XCTAssertEqual(s.queue.map(\.dish),[.lemonade,.tart,.milk])
        for id in 0...1 {
            var match=s
            let pinned:Treat=id==0 ? .milk:.tart
            match.selectedTicket=s.queue.first(where:{$0.dish==pinned})?.id
            match.chefs[id].hand=Platter(food:.raw(.berry))
            let next=match.hint(for:id)
            XCTAssertEqual(next.dish,id==0 ? .tart:.milk)
            let cell=try XCTUnwrap(next.tile)
            XCTAssertEqual(match.tables[cell]?.kind,id==0 ? .tool(.board):.tool(.press))
        }
    }

    func testBothRooftopsMakeProgressAtDifferentTapRates() {
        for (level,seed) in [(10,4),(15,2),(21,7),(27,25),(27,(200100 ^ (200100+27*304))+1)] {
            var s=Shift(kitchen:ServiceBook.kitchen(level),seed:seed,team:true)
            var next=[5,11]
            var last=0
            var gap=0
            var served=0
            for _ in 0..<(s.kitchen.seconds*60) {
                for chef in 0...1 where next[chef]<=s.ticks {
                    next[chef]+=chef==0 ? 38:46
                    s.selectedTicket=chef==1 && s.queue.count>1 ? s.queue[1].id:nil
                    if case .use(let target)=s.hint(for:chef).task {
                        s.send(.station(target),as:chef)
                    }
                }
                s.step()
                if served != s.completed {served=s.completed;last=s.ticks}
                gap=max(gap,s.ticks-last)
            }
            XCTAssertTrue(s.ended)
            XCTAssertGreaterThanOrEqual(s.stars,1,"Kitchen \(level)")
            XCTAssertLessThan(gap,35*60,"Kitchen \(level)")
        }
    }
}
