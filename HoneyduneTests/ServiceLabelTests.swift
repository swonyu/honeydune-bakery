import SwiftUI
import XCTest
@testable import Honeydune

final class ServiceLabelTests:XCTestCase {
    func testTagAvoidsBothChefsTicketsAndThumbControls() throws {
        for (w,h) in [(320,548),(375,647),(390,763),(402,781),(440,883)] {
            let layout=ServiceLayout(size:CGSize(width:w,height:h),insets:EdgeInsets())
            let station=CGPoint(x:CGFloat(w)/2,y:CGFloat(h)/2)
            let top=try XCTUnwrap(layout.stationLabel(center:station,tall:true,chefs:[]))
            XCTAssertFalse(top.below)
            let lower=try XCTUnwrap(layout.stationLabel(center:station,tall:true,chefs:[top.point]))
            XCTAssertTrue(lower.below)
            XCTAssertNil(layout.stationLabel(center:station,tall:true,chefs:[lower.point,top.point]))
            XCTAssertNil(layout.stationLabel(center:CGPoint(x:40,y:72),tall:false,chefs:[]))
            XCTAssertNil(layout.stationLabel(center:CGPoint(x:40,y:CGFloat(h)-10),tall:false,chefs:[]))
            let edge=try XCTUnwrap(layout.stationLabel(center:CGPoint(x:8,y:station.y),tall:false,chefs:[]))
            XCTAssertGreaterThanOrEqual(edge.point.x,44)
        }
    }

    func testMessageMovesAwayFromTheActiveWorkArea() {
        let layout=ServiceLayout(size:CGSize(width:393,height:765),insets:EdgeInsets())
        let base=layout.noticeY(chefs:[],focus:nil)
        let head=CGPoint(x:197,y:base)
        let raised=layout.noticeY(chefs:[head],focus:nil)
        XCTAssertLessThan(raised,base)
        XCTAssertGreaterThan(raised,layout.rowHeight+layout.ticketHeight+17)
        XCTAssertEqual(layout.noticeY(chefs:[],focus:head),raised)
        XCTAssertEqual(layout.noticeY(chefs:[head,CGPoint(x:120,y:raised)],focus:nil),base)
    }
}
