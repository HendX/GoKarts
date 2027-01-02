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
                    index = MenuFocus.move(index,by:delta,count:count)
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
            XCTAssertEqual(RaceSetupField.rows(event:preset,editingRules:true),preset == .custom ? first : first+common)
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

extension SetupFocusTests {
    func testHandoffAndRulesReturn() {
        for count in 1...12 {
            for i in 0..<count {
                XCTAssertEqual(MenuFocus.scrollTarget(i,count:count,directional:false),-1)
                XCTAssertEqual(MenuFocus.scrollTarget(i,count:count,directional:true),i)
            }
            XCTAssertEqual(MenuFocus.scrollTarget(count,count:count,directional:true),-1)
        }
        for editing in [true,false] {
            for connected in [true,false] {
                XCTAssertEqual(SetupFocus.landing(editing:editing,canDrive:connected),
                               connected && !editing ? .launch : .circuit)
            }
        }
    }
}

extension SetupFocusTests {
    func testElevatedPreviewPreservesAllSectorBoundaries() throws {
        let site = EventTrack.deck(.driftCity)
        let relief = try XCTUnwrap(MapRelief(site.circuit(reverse:false,terrain:nil)))
        XCTAssertEqual(relief.bands.first?.level,0)
        XCTAssertEqual(relief.bands.last?.level,12)
        for sector in 0..<3 {
            let width = MapRelief.count/3
            let samples = relief.bands.filter { $0.sector == sector }.flatMap { Array($0.start..<$0.end) }
            XCTAssertEqual(samples.sorted(),Array((sector*width)..<((sector+1)*width)))
        }
    }
}
