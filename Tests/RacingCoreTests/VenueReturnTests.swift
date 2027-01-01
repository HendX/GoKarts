import XCTest
import RacingCore
@testable import Apex

final class VenueReturnTests: XCTestCase {
    func testAlternateAndFilterSurviveSetup() throws {
        var menu = OfflineCircuits.menu(.kart(.hindmarsh))
        let home = try XCTUnwrap(menu.layout)
        let venue = EventTrack.world(.moorePark).siteName
        menu.send(.preview(venue))
        menu.send(.move(0,-1))
        menu.send(.move(1,0))
        let alternate = try XCTUnwrap(menu.layouts.dropFirst().first)
        XCTAssertEqual(menu.send(.confirm),.select(alternate))
        menu.send(.move(0,-1))
        for _ in menu.options(.state) where menu.choices[.state] != "NSW" {
            menu.send(.confirm)
        }
        menu.restore(layout:alternate)
        XCTAssertEqual(menu.choices[.state],"NSW")
        XCTAssertNil(menu.filter)
        XCTAssertFalse(menu.choosingLayout)
        XCTAssertEqual(menu.send(.confirm),.select(alternate))
        menu.restore(layout:home)
        XCTAssertNil(menu.choices[.state])
        menu.send(.preview(venue))
        XCTAssertEqual(menu.layout,alternate)
        menu.send(.move(0,-1))
        XCTAssertEqual(menu.send(.back),.stay)
        XCTAssertEqual(menu.send(.back),.exit)
    }

    func testEveryRouteIsReachableAfterReturn() {
        var menu = OfflineCircuits.menu(.kart(.hindmarsh))
        for entry in menu.entries {
            for id in entry.layouts {
                menu.restore(layout:id)
                menu.restore(layout:"unknown-layout")
                XCTAssertEqual(menu.preview,entry.key)
                XCTAssertEqual(menu.send(.confirm),.select(id))
            }
        }
    }
}
