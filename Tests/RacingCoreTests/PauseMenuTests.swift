import SwiftUI
import XCTest
import RacingCore
@testable import Apex

final class PauseMenuTests: XCTestCase {
    @MainActor func testRaceHUDScalesDrawingAndLayoutTogetherAt4K() throws {
        let s = Session()
        func dimensions(_ size: RaceHUDSize,_ width: Int,_ height: Int) throws -> CGSize {
            let scale = size.scale(in:CGSize(width:width,height:height))
            let row = HStack(spacing:12) {
                DrivingInstruments(pose:s.pose,vehicle:.four,formula:nil,showBattery:false)
                TrackMap(s:s).frame(width:196,height:128)
            }.fixedSize().scaledRaceHUD(scale)
            let image = try XCTUnwrap(ImageRenderer(content:row).cgImage)
            return CGSize(width:image.width,height:image.height)
        }
        let base = try dimensions(.auto,1280,720)
        for (width,height,factor) in [(1920,1080,1.5),(3840,2160,3.0)] {
            let normal = try dimensions(.auto,width,height), large = try dimensions(.large,width,height)
            XCTAssertEqual(normal.width,base.width*factor,accuracy:3)
            XCTAssertEqual(normal.height,base.height*factor,accuracy:2)
            XCTAssertGreaterThan(large.width,normal.width*1.1)
        }
    }

    @MainActor func testRaisedHUDLiftsRenderedPedalsByTheChosenHeight() throws {
        let s = Session(), regionHeight: CGFloat = 500
        func brakeLine(_ height: RaceHUDHeight) throws -> Int {
            var pose = s.pose
            pose.input = Controls(brake:1)
            let instruments = DrivingInstruments(pose:pose,vehicle:.four,formula:nil,showBattery:false)
                .positionedRaceInstruments(height)
                .frame(width:760,height:regionHeight).background(.black)
            let image = try XCTUnwrap(ImageRenderer(content:instruments).cgImage)
            let pixels = NSBitmapImageRep(cgImage:image)
            var rows: [Int] = []
            for y in 0..<image.height {
                // The filled red brake bar is the only extended red line in the dash.
                var red = 0
                for x in stride(from:image.width/2,to:image.width,by:2) {
                    if let c = pixels.colorAt(x:x,y:y)?.usingColorSpace(.sRGB),
                       c.redComponent > 0.8 && c.greenComponent < 0.5 && c.blueComponent < 0.5 { red += 1 }
                }
                if red >= 20 { rows.append(y) }
            }
            return try XCTUnwrap(rows.last)
        }
        let low = try brakeLine(.low), raised = try brakeLine(.raised), high = try brakeLine(.high)
        XCTAssertEqual(Double(low-raised),95,accuracy:1)
        XCTAssertEqual(Double(low-high),180,accuracy:1)
    }

    func testControlCommandFTogglesOncePerPress() throws {
        let chord: NSEvent.ModifierFlags = [.control,.command]
        var toggles = 0
        func send(_ flags: NSEvent.ModifierFlags, letter: String = "f", repeating: Bool = false,
                  type: NSEvent.EventType = .keyDown) throws -> Bool {
            let event = try XCTUnwrap(NSEvent.keyEvent(with:type,location:.zero,modifierFlags:flags,
                                                      timestamp:0,windowNumber:0,context:nil,characters:letter,
                                                      charactersIgnoringModifiers:letter,isARepeat:repeating,keyCode:3))
            return Session.handleFullScreenShortcut(event) { toggles += 1 }
        }
        XCTAssertTrue(try send(chord))
        XCTAssertTrue(try send(chord,repeating:true))
        XCTAssertFalse(try send(chord,type:.keyUp))
        XCTAssertEqual(toggles,1)
        for flags: NSEvent.ModifierFlags in [[],.command,.control,chord.union(.shift),chord.union(.option)] {
            XCTAssertFalse(try send(flags))
        }
        XCTAssertFalse(try send(chord,letter:"g"))
        XCTAssertTrue(try send(chord.union(.capsLock),letter:"F"))
        XCTAssertEqual(toggles,2)
    }

    @MainActor func testPoorakaMapGrowsWithThePickerViewport() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.trial)
        s.pickTrack(.world(.pooraka))
        func sectorBounds(width: CGFloat,height: CGFloat) throws -> CGRect {
            let picker = GameMenu(s:s,page:.tracks,preview:true).trackPicker
                .frame(width:width,height:height).background(.black)
            let image = try XCTUnwrap(ImageRenderer(content:picker).cgImage)
            let pixels = NSBitmapImageRep(cgImage:image)
            var bounds = CGRect.null
            for y in stride(from:0,to:image.height,by:4) {
                for x in stride(from:image.width/2,to:image.width,by:4) {
                    guard let c = pixels.colorAt(x:x,y:y)?.usingColorSpace(.sRGB),
                          c.blueComponent > 0.92, c.greenComponent > 0.74, c.redComponent < 0.55 else { continue }
                    bounds = bounds.union(CGRect(x:x,y:y,width:1,height:1))
                }
            }
            return bounds
        }
        // The track picker inside the minimum window and a 5K display at 2×.
        let compact = try sectorBounds(width:916,height:550)
        let large = try sectorBounds(width:2476,height:1290)
        XCTAssertGreaterThan(compact.width,125)
        XCTAssertGreaterThan(large.width,compact.width*2.5)
        XCTAssertGreaterThan(large.height,compact.height*2.5)
    }

    @MainActor func testControllerNavigatesHostedPauseMenu() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil)
        s.chooseInput(.gamepad)
        let host = NSHostingView(rootView:Dashboard(session:s,preview:false).frame(width:1000,height:700))
        host.frame = CGRect(x:0,y:0,width:1000,height:700)
        func layout() {
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.025))
            host.layoutSubtreeIfNeeded()
        }
        var time = 0.0
        func input(_ change: (inout PadState) -> Void) {
            var pad = PadState()
            change(&pad)
            time += 0.03
            s.handlePad(pad,time:time,dt:0.03)
            layout()
        }
        layout()
        s.chooseMode(.trial)
        layout()
        s.enterGarage()
        layout()
        s.startEvent()
        layout()
        input { $0.menu = true }
        XCTAssertEqual(s.menu.last,.pause)
        XCTAssertEqual(s.selectedEventAction,.resume)
        input { $0.y = -1 }
        XCTAssertEqual(s.selectedEventAction,.settings)
        input { $0.confirm = true }
        XCTAssertEqual(s.menu.last,.settings)
        input { _ in }
        let inSettings = try XCTUnwrap(s.nav.focus)
        input { $0.y = -1 }
        XCTAssertNotEqual(s.nav.focus,inSettings)
        input { $0.back = true }
        XCTAssertEqual(s.menu.last,.pause)
        XCTAssertEqual(s.selectedEventAction,.settings)
        input { $0.y = -1 }
        XCTAssertEqual(s.selectedEventAction,.assists)
        input { $0.confirm = true }
        XCTAssertEqual(s.menu.last,.assists)
        input { _ in }
        input { $0.x = -1 }
        input { $0.confirm = true }
        XCTAssertFalse(s.guide)
        input { $0.back = true }
        XCTAssertEqual(s.menu.last,.pause)
        input { $0.y = 1 }
        input { _ in }
        input { $0.y = 1 }
        input { $0.confirm = true }
        XCTAssertTrue(s.running)
        XCTAssertTrue(s.menu.isEmpty)
    }

    @MainActor func testControllerScrollsTheEntireCircuitCatalogueAndReturnsFromGarage() throws {
        try checkCatalogue(.development,horizontal:false)
        try checkCatalogue(GameFeatures(edition:.circuitPreview),horizontal:true)
    }

    @MainActor private func checkCatalogue(_ features: GameFeatures,horizontal: Bool) throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil,features:features)
        let next = horizontal ? SIMD2(1,0) : SIMD2(0,1)
        func offset(_ scroll: NSScrollView) -> CGFloat {
            horizontal ? scroll.documentVisibleRect.minX : scroll.documentVisibleRect.minY
        }
        s.chooseMode(.trial)
        let host = NSHostingView(rootView:Dashboard(session:s,preview:false).frame(width:1000,height:700))
        host.frame = CGRect(x:0,y:0,width:1000,height:700)
        func layout() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.015))
            host.layoutSubtreeIfNeeded()
        }
        func scrollView(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap(scrollView).first
        }
        layout()
        let scroll = try XCTUnwrap(scrollView(host))
        if horizontal {
            XCTAssertFalse(scroll.hasHorizontalScroller)
            XCTAssertFalse(scroll.hasVerticalScroller)
            let strip = scroll.convert(scroll.bounds,to:host)
            XCTAssertEqual(strip.minX,host.bounds.minX,accuracy:1)
            XCTAssertEqual(strip.maxX,host.bounds.maxX,accuracy:1)
        }
        for site in s.trackSites.dropFirst() {
            s.moveMenuFocus(next)
            layout()
            XCTAssertEqual(s.eventTrack.siteName,site.siteName)
            if horizontal && site.isMoorePark {
                let tile = s.nav.focus
                s.moveMenuFocus(SIMD2(0,-1))
                layout()
                XCTAssertNotEqual(s.nav.focus,tile)
                s.moveMenuFocus(SIMD2(1,0))
                layout()
                XCTAssertTrue(s.eventTrack.isMoorePark)
                XCTAssertNotEqual(s.eventTrack,site)
                s.moveMenuFocus(SIMD2(0,1))
                layout()
                XCTAssertEqual(s.nav.focus,tile)
            }
            if horizontal {
                let rect = try XCTUnwrap(s.nav.focusedFrame)
                XCTAssertGreaterThanOrEqual(rect.minX,0)
                XCTAssertLessThanOrEqual(rect.maxX,host.bounds.width)
            }
        }
        XCTAssertGreaterThan(offset(scroll),0)
        let end = offset(scroll)
        XCTAssertLessThan(try XCTUnwrap(s.nav.focusedFrame).maxY,host.bounds.height)
        s.activateMenuItem()
        layout()
        XCTAssertEqual(s.menu.last,.vehicles)
        s.menuBack()
        layout()
        XCTAssertEqual(s.eventTrack,s.trackSites.last)
        let returning = try XCTUnwrap(scrollView(host))
        XCTAssertEqual(offset(returning),end,accuracy:2)
        for site in s.trackSites.reversed().dropFirst() {
            s.moveMenuFocus(.zero &- next)
            layout()
            XCTAssertEqual(s.eventTrack.siteName,site.siteName)
            if horizontal {
                let rect = try XCTUnwrap(s.nav.focusedFrame)
                XCTAssertGreaterThanOrEqual(rect.minX,0)
                XCTAssertLessThanOrEqual(rect.maxX,host.bounds.width)
            }
        }
        XCTAssertLessThan(offset(returning),4)
    }

    @MainActor func testControllerPreviewsAndExplicitlyStartsThroughTheHostedGarage() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil)
        let host = NSHostingView(rootView:Dashboard(session:s,preview:false).frame(width:1000,height:700))
        host.frame = CGRect(x:0,y:0,width:1000,height:700)
        var now = 0.0
        func layout() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.035))
            host.layoutSubtreeIfNeeded()
        }
        func pressA() {
            now += 0.1
            var pad = PadState()
            s.handlePad(pad,time:now,dt:1/60)
            pad.confirm = true
            s.handlePad(pad,time:now+0.02,dt:1/60)
            layout()
        }
        layout()
        XCTAssertNotNil(s.nav.focus)
        pressA()
        XCTAssertEqual(s.menu.last,.tracks)
        pressA()
        XCTAssertEqual(s.menu.last,.vehicles)
        let start = try XCTUnwrap(s.nav.focus)
        s.moveMenuFocus(SIMD2(-1,0))
        layout()
        let selected = s.selectedVehicle
        XCTAssertNotEqual(s.nav.focus,start)
        pressA()
        XCTAssertEqual(s.menu.last,.vehicles)
        XCTAssertEqual(s.nav.focus,start)
        XCTAssertFalse(s.playing)
        pressA()
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertTrue(s.playing)
        XCTAssertEqual(s.vehicle,selected)
    }

    @MainActor func testHighlightIsPaintedOnTheSelectedPauseRow() throws {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.chooseMode(.trial)
        s.enterGarage()
        s.startEvent()
        s.pauseMenu()
        func filledRowCenterY() throws -> Double {
            let rows = GameMenu(s:s,page:.pause,preview:true)
                .frame(width:1000,height:700).preferredColorScheme(.dark)
            let image = try XCTUnwrap(ImageRenderer(content:rows).cgImage)
            let pixels = NSBitmapImageRep(cgImage:image)
            // Scan the blank portion of the action column, clear of text and icons.
            let fill = (240..<550).filter { y in
                guard let c = pixels.colorAt(x:245,y:y)?.usingColorSpace(.sRGB) else { return false }
                return c.greenComponent > 0.8 && c.redComponent > 0.9 && c.blueComponent > 0.65 && c.blueComponent < 0.96
            }
            XCTAssertGreaterThanOrEqual(fill.count,50)
            return Double(fill.reduce(0,+))/Double(max(1,fill.count))
        }
        let resume = try filledRowCenterY()
        var pad = PadState()
        pad.y = -1
        s.handlePad(pad,time:1,dt:1/60)
        XCTAssertEqual(s.selectedEventAction,.settings)
        let settings = try filledRowCenterY()
        XCTAssertEqual(abs(settings-resume),78,accuracy:2)
    }

    @MainActor func testConsumerPauseSettingsReturnAndExit() {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.chooseMode(.trial)
        s.enterGarage()
        s.startEvent()
        s.pauseMenu()
        XCTAssertEqual(s.eventMenuActions,[.resume,.settings,.restart,.exit])
        s.moveMenuFocus(SIMD2(0,1))
        s.activateMenuItem()
        for action in [EventMenuAction.assists,.ghosts] {
            s.performEventAction(action)
            XCTAssertEqual(s.menu.last,action == .assists ? .assists : .ghosts)
            s.menuBack()
            XCTAssertEqual(s.menu,[.pause,.settings])
        }
        s.menuBack()
        XCTAssertEqual(s.selectedEventAction,.settings)
        s.moveMenuFocus(SIMD2(0,1))
        XCTAssertEqual(s.selectedEventAction,.restart)
        s.activateMenuItem()
        XCTAssertTrue(s.menu.isEmpty)
        s.pauseMenu()
        XCTAssertEqual(s.selectedEventAction,.resume)
        for _ in 0..<3 { s.moveMenuFocus(SIMD2(0,1)) }
        s.activateMenuItem()
        XCTAssertEqual(s.menu,[.home])
    }

    func testIntermissionRowsAreReversibleAndBounded() {
        XCTAssertEqual(EventMenuAction.finishRows(quick:true,hasNext:false).map(\.quickTitle),
                       ["Race again","Race setup","Main Menu"])
        for (paused,next,expected): (Bool,Bool,[EventMenuAction]) in [
            (true,false,[.resume,.settings,.restart,.exit]),
            (false,true,[.nextRound,.restart,.exit]),
            (false,false,[.restart,.exit])
        ] {
            let rows = paused ? EventMenuAction.pauseRows : EventMenuAction.finishRows(quick:false,hasNext:next)
            XCTAssertEqual(rows,expected)
            XCTAssertEqual(rows.first?.moving(-1,in:rows),rows.first)
            XCTAssertEqual(rows.last?.moving(1,in:rows),rows.last)
            for (a,b) in zip(rows,rows.dropFirst()) {
                XCTAssertEqual(a.moving(1,in:rows),b)
                XCTAssertEqual(b.moving(-1,in:rows),a)
            }
        }
    }

    func testHeldInputRestartsAndExitsUsingTheVisibleRows() {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.trial)
        s.enterGarage()
        s.startEvent()
        s.chooseInput(.gamepad)
        var time = 0.0
        func input(menu: Bool = false, y: Float = 0, a: Bool = false) {
            var pad = PadState()
            pad.menu = menu; pad.y = y; pad.confirm = a
            time += 0.41
            s.handlePad(pad,time:time,dt:1/60)
        }
        s.advanceDrive(0.6,Controls(gas:1),digital:false)
        XCTAssertEqual(s.runInRemaining,2.4,accuracy:0.01)
        XCTAssertEqual(s.drive.elapsed,0)
        input(menu:true,y:-1)
        input(menu:true,y:-1)
        XCTAssertEqual(s.selectedEventAction,.resume)
        input()
        input(y:-1)
        input(y:-1)
        XCTAssertEqual(s.selectedEventAction,.assists)
        input(y:-1)
        XCTAssertEqual(s.selectedEventAction,.ghosts)
        input(a:true)
        XCTAssertEqual(s.menu.last,.ghosts)
        s.selectGhost(.pro)
        s.menuBack()
        input(y:-1)
        XCTAssertEqual(s.selectedEventAction,.sessionInfo)
        input(a:true)
        XCTAssertEqual(s.menu,[.pause,.sessionInfo])
        s.menuBack()
        XCTAssertEqual(s.selectedEventAction,.sessionInfo)
        input(y:-1)
        XCTAssertEqual(s.selectedEventAction,.restart)
        input(a:true)
        XCTAssertEqual(s.trial.pace,.pro)
        XCTAssertNotNil(s.trial.opponent)
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertEqual(s.drive.elapsed,0)
        input(menu:true)
        XCTAssertEqual(s.selectedEventAction,.resume)
        for _ in s.eventMenuActions.dropFirst() { input(y:-1) }
        XCTAssertEqual(s.selectedEventAction,.exit)
        input(a:true)
        XCTAssertEqual(s.menu,[.home])
        XCTAssertNil(s.eventMode)
    }

    func testGhostChoiceSurvivesRelaunchAndSwitchingThroughRaceMode() throws {
        let name = "apex.ghost-selection."+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { storage.removePersistentDomain(forName:name) }
        func start(_ mode: GameMode,_ s: Session) {
            s.chooseMode(mode)
            s.enterGarage()
            s.startEvent()
        }

        let first = Session.mainMenu(storage:storage)
        start(.trial,first)
        first.pauseMenu()
        first.performEventAction(.ghosts)
        first.selectGhost(.club)
        first.menuBack()
        first.resumeEvent()
        func crossBeam(_ s: Session) {
            XCTAssertNil(s.drivingScene.ghost)
            s.advanceDrive(3,Controls(),digital:false)
            for _ in 0..<900 where s.drive.awaitingTimingLine { s.advanceDrive(1/120,Controls(gas:1),digital:false) }
            XCTAssertFalse(s.drive.awaitingTimingLine)
        }
        crossBeam(first)
        XCTAssertNotNil(first.drivingScene.ghost)

        let next = Session.mainMenu(storage:storage)
        start(.race,next)
        XCTAssertNil(next.drivingScene.ghost)
        next.leaveEvent()
        start(.trial,next)
        XCTAssertEqual(next.trial.pace,.club)
        crossBeam(next)
        XCTAssertNotNil(next.drivingScene.ghost)
        next.selectGhost(.solo)
        XCTAssertNil(next.drivingScene.ghost)
    }

    func testPracticeAndFinishUseTheirOwnRows() {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.practice)
        s.enterGarage()
        s.startEvent()
        s.pauseMenu()
        XCTAssertEqual(s.eventMenuActions,[.resume,.settings,.assists,.tools,.restart,.exit])
        s.moveMenuFocus(SIMD2(0,1))
        s.moveMenuFocus(SIMD2(0,1))
        s.moveMenuFocus(SIMD2(0,1))
        s.activateMenuItem()
        XCTAssertEqual(s.panel,.tools)
        s.panel = nil
        s.chooseMode(.race)
        s.enterGarage()
        s.startEvent()
        s.menu = [.finish]
        XCTAssertEqual(s.eventMenuActions,[.restart,.garage,.exit])
        XCTAssertEqual(s.selectedEventAction,.restart)
        s.moveMenuFocus(SIMD2(0,1))
        XCTAssertEqual(s.selectedEventAction,.garage)
        s.moveMenuFocus(SIMD2(0,1))
        XCTAssertEqual(s.selectedEventAction,.exit)
        s.activateMenuItem()
        XCTAssertEqual(s.menu,[.home])
    }
}
