import SwiftUI
import XCTest
import RacingCore
@testable import Apex

final class CatalogueReturnTests: XCTestCase {
    func testLayoutNamesOnlyDistinguishMultipleRoutes() {
        XCTAssertEqual(EventTrack.world(.bayswater).consumerTitle,"Bayswater")
        XCTAssertEqual(EventTrack.world(.oxley).consumerTitle,"Oxley")
        XCTAssertEqual(EventTrack.world(.mooreInfield).venueTitle,"Moore Park")
        XCTAssertNotEqual(EventTrack.world(.mooreInfield).consumerTitle,EventTrack.world(.moorePark).consumerTitle)
    }

    func testOverflowExposesPartOfNextTile() {
        XCTAssertEqual(CircuitViewport.height(540,stride:120,count:5),537.6,accuracy:0.01)
        XCTAssertEqual(CircuitViewport.height(480,stride:120,count:5),417.6,accuracy:0.01)
        XCTAssertEqual(CircuitViewport.height(540,stride:120,count:4),480)
        XCTAssertEqual(CircuitViewport.height(218,stride:87,count:5),215.76,accuracy:0.01)
    }

    @MainActor func testConsumerHomeFocusSelectsCamera() {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil,features:.shipping)
        let host = NSHostingView(rootView:Dashboard(session:s,preview:false).frame(width:1000,height:700))
        host.frame = CGRect(x:0,y:0,width:1000,height:700)
        for shot in HomeShot.allCases {
            if shot != .trial { s.moveMenuFocus(SIMD2(0,1)) }
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.04))
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(s.nav.homeShot,shot)
        }
    }

    @MainActor func testNationalCombinationsAndAdmission() {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race)
        s.filterCircuits(.australia)
        XCTAssertEqual(s.catalogueSummary,"21 venues / 28 layouts")
        XCTAssertEqual(s.nationalOptions(.state),["SA","VIC","ACT","NSW","QLD","TAS","WA"])
        s.cycleNational(.state)
        s.cycleNational(.use)
        s.cycleNational(.setting)
        XCTAssertEqual(s.trackSites,[.layout(.monartoA),.world(.nuriootpa)])
        XCTAssertEqual(s.nationalOptions(.power),[])
        s.cycleNational(.power)
        XCTAssertEqual(s.eventTrack,.layout(.monartoA))
        s.filterCircuits(.australia)
        s.cycleNational(.state)
        s.cycleNational(.state)
        s.cycleNational(.power)
        XCTAssertEqual(s.trackSites,[.deck(.braybrook),.deck(.campbellfield),.deck(.moorabbin),.world(.thomastown)])
        XCTAssertEqual(s.catalogueSummary,"4 venues / 4 layouts")
        s.cycleNational(.power)
        XCTAssertEqual(s.trackSites,[.kart(.auscarts),.world(.bayswater)])
        XCTAssertEqual(s.catalogueSummary,"2 venues / 2 layouts")
        s.pickTrack(.world(.pooraka))
        XCTAssertTrue(s.national.choices.isEmpty)
        s.cycleNational(.setting)
        s.cycleNational(.setting)
        XCTAssertEqual(s.trackSites,[.deck(.driftCity),.deck(.bibraLake),.deck(.joondalup),.deck(.malaga),.deck(.braybrook),.deck(.campbellfield),.deck(.moorabbin)])
        XCTAssertEqual(s.catalogueSummary,"7 venues / 7 layouts")
        s.chooseMode(.online)
        XCTAssertFalse(s.trackSites.isEmpty)
        XCTAssertTrue(s.trackSites.allSatisfy { $0.admission.released })
    }

    @MainActor func testNationalControllerJourney() throws {
        _ = NSApplication.shared
        for w in [1000,3840] {
            let s = Session.mainMenu(storage:nil)
            s.chooseMode(.race)
            let size = CGSize(width:w,height:w == 1000 ? 700 : 2160)
            let host = NSHostingView(rootView:Dashboard(session:s,preview:false).frame(width:size.width,height:size.height))
            host.frame = CGRect(origin:.zero,size:size)
            func layout() {
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until:Date(timeIntervalSinceNow:0.04))
                host.layoutSubtreeIfNeeded()
            }
            func move(_ x:Int,_ y:Int) { s.moveMenuFocus(SIMD2(x,y)); layout() }
            func select() { s.activateMenuItem(); layout() }
            layout()
            move(-1,0); move(1,0); select()
            move(0,-1); select()
            move(1,0); select()
            move(1,0); select()
            XCTAssertEqual(s.national.choices,[.state:"SA",.use:"Club",.setting:"Outdoor"])
            move(0,1); move(0,1)
            move(1,0); move(1,0)
            XCTAssertEqual(s.eventTrack,.layout(.monartoB))
            select(); select()
            XCTAssertEqual(s.menu.last,.vehicles)
            XCTAssertEqual(s.selectedVehicle,.two)
            s.menuBack(); layout()
            XCTAssertEqual(s.eventTrack,.layout(.monartoB))
            move(0,1)
            XCTAssertEqual(s.eventTrack,.world(.nuriootpa))
        }
    }

    @MainActor func testAustralianVenuesRetainLocalRoutesAndDirection() {
        let s = Session.mainMenu(storage:nil)
        s.circuitLab = true
        s.chooseMode(.race)
        s.filterCircuits(.australia)
        XCTAssertEqual(s.trackSites,[.kart(.hindmarsh),.kart(.auscarts),.layout(.bendGP),
                                     .layout(.monartoA),.world(.nuriootpa),.world(.portElliot),
                                     .world(.pooraka),.world(.kartmania),.deck(.driftCity),
                                     .world(.ozEkarts),.world(.bolivar),.world(.xkarts),.world(.mallala),.world(.powerKart),.world(.kingston),.world(.oxley),.deck(.bibraLake),.deck(.joondalup),.deck(.malaga),.deck(.braybrook),.deck(.campbellfield),.deck(.moorabbin),.world(.moorePark),.world(.thomastown),.world(.bayswater)])
        XCTAssertEqual(s.trackSites.map(\.routeCount).reduce(0,+),34)
        s.pickTrack(.layout(.monartoD))
        s.reverseGrid = true
        s.browseSite(.layout(.bendGP))
        XCTAssertFalse(s.reverseGrid)
        s.pickTrack(.layout(.bendChallenge))
        s.filterCircuits(.indoor)
        s.filterCircuits(.australia)
        s.browseSite(.layout(.monartoA))
        XCTAssertEqual(s.eventTrack,.layout(.monartoD))
        XCTAssertTrue(s.reverseGrid)
        s.browseSite(.world(.nuriootpa))
        XCTAssertFalse(s.reverseGrid)
        s.browseSite(.layout(.bendGP))
        XCTAssertEqual(s.eventTrack,.layout(.bendChallenge))
        s.pickTrack(.world(.genk))
        XCTAssertEqual(s.circuitFilter,.all)
        s.browseSite(.deck(.nitro))
        s.pickTrack(.deck(.combined))
        s.browseSite(.world(.genk))
        s.browseSite(.deck(.nitro))
        XCTAssertEqual(s.eventTrack,.deck(.combined))
    }

    @MainActor func testFilterShortcutAndRouteReturnInHostedCatalogue() throws {
        _ = NSApplication.shared
        for (w,h,lab) in [(1000,700,false),(3840,2160,false),(3440,1440,false),(1000,700,true),(3840,2160,true)] {
            let s = Session.mainMenu(storage:nil)
            s.circuitLab = lab
            s.chooseMode(.race)
            s.pickTrack(lab ? .world(.killarney) : .kart(.hindmarsh))
            let host = NSHostingView(rootView:Dashboard(session:s,preview:false).frame(width:CGFloat(w),height:CGFloat(h)))
            host.frame = CGRect(x:0,y:0,width:w,height:h)
            func layout() {
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until:Date(timeIntervalSinceNow:0.025))
                host.layoutSubtreeIfNeeded()
            }
            func step(_ x:Int,_ y:Int) {
                s.moveMenuFocus(SIMD2(x,y))
                layout()
            }
            layout()
            step(-1,0)
            step(1,0)
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.circuitFilter,.australia)
            XCTAssertEqual(s.eventTrack,.kart(.hindmarsh))
            step(0,1)
            for _ in 0..<3 { step(0,1) }
            XCTAssertEqual(s.eventTrack,.layout(.monartoA))
            step(1,0)
            step(1,0)
            XCTAssertEqual(s.eventTrack,.layout(.monartoB))
            s.activateMenuItem()
            layout()
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.menu.last,.vehicles)
            s.menuBack()
            layout()
            step(0,1)
            XCTAssertEqual(s.eventTrack,.world(.nuriootpa))
            step(0,-1)
            XCTAssertEqual(s.eventTrack,.layout(.monartoB))
            XCTAssertLessThan(try XCTUnwrap(s.nav.focusedFrame).maxY,host.bounds.height)
            if !lab {
                for next: EventTrack in [.world(.nuriootpa),.world(.portElliot),.world(.pooraka)] {
                    step(0,1)
                    XCTAssertEqual(s.eventTrack,next)
                }
                step(0,1)
                XCTAssertEqual(s.eventTrack,.deck(.driftCity))
                XCTAssertLessThan(try XCTUnwrap(s.nav.focusedFrame).maxY,host.bounds.height)
                s.activateMenuItem()
                layout()
                XCTAssertEqual(s.menu.last,.vehicles)
                XCTAssertEqual(s.selectedVehicle,.electric)
                s.menuBack()
                layout()
                step(0,-1)
                XCTAssertEqual(s.eventTrack,.world(.pooraka))
                s.activateMenuItem()
                layout()
                XCTAssertEqual(s.menu.last,.vehicles)
                XCTAssertEqual(s.selectedVehicle,.four)
                s.menuBack()
                layout()
                step(0,-1)
                XCTAssertEqual(s.eventTrack,.world(.portElliot))
                continue
            }
            for next: EventTrack in [.world(.nuriootpa),.world(.portElliot),.world(.pooraka),.world(.kartmania),.deck(.driftCity)] {
                step(0,1)
                XCTAssertEqual(s.eventTrack,next)
                let rect = try XCTUnwrap(s.nav.focusedFrame)
                XCTAssertGreaterThan(rect.minY,0)
                XCTAssertLessThan(rect.maxY,host.bounds.height)
            }
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.menu.last,.vehicles)
            XCTAssertEqual(s.selectedVehicle,.electric)
            s.menuBack()
            layout()
            step(0,-1)
            XCTAssertEqual(s.eventTrack,.world(.kartmania))
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.menu.last,.vehicles)
            XCTAssertEqual(s.selectedVehicle,.four)
            s.menuBack()
            layout()
            for site: EventTrack in [.deck(.driftCity),.world(.ozEkarts),.world(.bolivar),.world(.xkarts)] {
                step(0,1)
                XCTAssertEqual(s.eventTrack,site)
                XCTAssertLessThan(try XCTUnwrap(s.nav.focusedFrame).maxY,host.bounds.height)
            }
            step(0,1)
            XCTAssertEqual(s.eventTrack,.world(.mallala))
            XCTAssertLessThan(try XCTUnwrap(s.nav.focusedFrame).maxY,host.bounds.height)
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.menu.last,.vehicles)
            XCTAssertEqual(s.selectedVehicle,.rt8)
            s.menuBack()
            layout()
            step(0,-1)
            XCTAssertEqual(s.eventTrack,.world(.xkarts))
            step(1,0)
            step(1,0)
            XCTAssertEqual(s.eventTrack,.world(.xkartsJunior))
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.menu.last,.tracks)
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.menu.last,.vehicles)
            XCTAssertEqual(s.selectedVehicle,.electric)
            s.menuBack()
            layout()
            step(0,-1)
            XCTAssertEqual(s.eventTrack,.world(.bolivar))
            step(1,0)
            step(1,0)
            XCTAssertEqual(s.eventTrack,.world(.bolivarClassic))
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.menu.last,.tracks)
            s.activateMenuItem()
            layout()
            XCTAssertEqual(s.selectedVehicle,.two)
        }
    }
}
