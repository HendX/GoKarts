import XCTest
import RacingCore
@testable import Apex

final class VenueReturnTests: XCTestCase {
    func testAlternateSurvivesSetupWithoutFilterTargets() throws {
        var menu = OfflineCircuits.menu(.kart(.hindmarsh))
        let home = try XCTUnwrap(menu.layout)
        let venue = EventTrack.world(.moorePark).siteName
        menu.send(.preview(venue))
        menu.send(.move(0,-1))
        menu.send(.move(1,0))
        let alternate = try XCTUnwrap(menu.layouts.dropFirst().first)
        XCTAssertEqual(menu.send(.confirm),.select(alternate))
        menu.send(.move(0,-1))
        XCTAssertTrue(menu.filters.isEmpty)
        XCTAssertTrue(menu.choosingLayout)
        menu.send(.cycle(.state,1))
        menu.restore(layout:alternate)
        XCTAssertTrue(menu.choices.isEmpty)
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

extension VenueReturnTests {
    func testFocusDoesNotEraseLayoutSelection() {
        var menu = OfflineCircuits.menu(.world(.moorePark))
        menu.send(.move(0,-1))
        menu.send(.move(1,0))
        XCTAssertEqual(menu.layoutOptions.map(\.title),["Main 2024","Infield","Sprint"])
        XCTAssertEqual(menu.layoutOptions.filter(\.focused).map(\.title),["Infield"])
        menu.send(.move(0,1))
        XCTAssertFalse(menu.layoutOptions.contains(where:\.focused))
        XCTAssertEqual(menu.layoutOptions.filter(\.selected).map(\.title),["Infield"])
    }

    func testForegroundUsesAvailableHeightAndWidth() {
        let hd = MenuViewport(size:.init(width:1920,height:1080))
        let uhd = MenuViewport(size:.init(width:3840,height:2160))
        XCTAssertEqual(uhd.content,hd.content)
        XCTAssertEqual(uhd.scale,2)
        XCTAssertEqual(MenuViewport(size:.init(width:3440,height:1080)).scale,1)
        XCTAssertEqual(MenuViewport(size:.init(width:568,height:320)).browserHeight,300)
        XCTAssertEqual(MenuViewport(size:.init(width:844,height:390)).browserHeight,370)
    }
}
