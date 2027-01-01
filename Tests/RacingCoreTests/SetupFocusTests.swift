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
