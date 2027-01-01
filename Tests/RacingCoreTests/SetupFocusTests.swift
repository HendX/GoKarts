import RacingCore
import XCTest
@testable import Apex

final class SetupFocusTests: XCTestCase {
    func testReturnAndDisconnectedLanding() {
        XCTAssertEqual(SetupFocus.landing(editing:false),.launch)
        XCTAssertEqual(SetupFocus.landing(editing:true),.circuit)
        XCTAssertEqual(SetupFocus.landing(editing:false,canDrive:false),.circuit)
    }

    func testLongMenuAndPrimaryActionAreReachableBothWays() {
        for count in 2...14 {
            for delta in [-1,1] {
                var visited = Set<Int>()
                var index = count-1
                for _ in 0..<count {
                    visited.insert(index)
                    index = SetupFocus.move(index,by:delta,count:count)
                }
                XCTAssertEqual(index,count-1)
                XCTAssertEqual(visited,Set(0..<count))
            }
        }
    }
}

extension SetupFocusTests {
    func testEventSetupOrderingAndInlineRules() {
        let common: [RaceSetupField] = [.format,.length,.skill,.grid]
        XCTAssertEqual(RaceSetupField.rows(event:nil),common)
        XCTAssertEqual(RaceMeeting.Preset.initial,.cup)
        for preset in RaceMeeting.Preset.allCases {
            let first: [RaceSetupField] = preset == .custom ? [.preset,.rules] : [.preset]
            XCTAssertEqual(RaceSetupField.rows(event:preset),first+common)
            XCTAssertEqual(RaceSetupField.rows(event:preset,inlineRules:true),[.preset]+common)
        }
    }

    func testScheduleSeparatesQualifyingAndDoubleFinal() {
        let event = RaceMeeting.make(.custom,rules:.init(qualifier:.three,second:.pair,finale:.double,scoring:.wins),opponents:3)
        let rows = event.schedule(.minutes(5))
        XCTAssertEqual(rows.map(\.length),["3 laps","5 min","5 min","5 min"])
        XCTAssertEqual(rows.filter(\.current).map(\.number),["01"])
        XCTAssertEqual(rows.filter(\.doublePoints).map(\.number),["04"])
        XCTAssertEqual(event.schedule(.laps(1)).last?.length,"1 lap")
    }
}
