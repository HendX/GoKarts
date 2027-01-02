import RacingCore
import SwiftUI
import XCTest
@testable import Apex

final class RigJourneyTests: XCTestCase {
    func testLogicalCanvasTracksViewingSize() {
        let tv = MenuLayout(CGSize(width:3840,height:2160))
        for w: CGFloat in [1920,2560,3840] {
            let m = MenuLayout(CGSize(width:w,height:w*9/16))
            XCTAssertEqual(m.height,tv.height,accuracy:1)
            XCTAssertEqual(m.width,tv.width,accuracy:1)
            XCTAssertEqual(m.scale*1920,tv.scale*w/2,accuracy:0.01)
        }
        let wide = MenuLayout(CGSize(width:3440,height:1440))
        XCTAssertLessThan(wide.scale*wide.width,3150)
        XCTAssertTrue(MenuLayout(CGSize(width:1000,height:700)).compact)
    }

    @MainActor func testGarageControllerReachesEveryGridAndRestoresTheSelectedKart() throws {
        _ = NSApplication.shared
        for (width,height) in [(1000,700),(3840,2160),(3440,1440)] {
            for indoor in [false,true] {
                let s = Session.mainMenu(storage:nil)
                s.chooseMode(.race)
                s.pickTrack(indoor ? .kart(.hindmarsh) : .world(.nuriootpa))
                s.enterGarage()
                s.raceFormat = .minutes(99)
                let size = CGSize(width:width,height:height)
                let host = NSHostingView(rootView:Dashboard(session:s).frame(width:size.width,height:size.height))
                host.frame = CGRect(origin:.zero,size:size)
                func layout() {
                    host.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until:Date(timeIntervalSinceNow:0.04))
                    host.layoutSubtreeIfNeeded()
                }
                layout()
                let start = try XCTUnwrap(s.nav.focus)
                let original = s.selectedVehicle
                s.moveMenuFocus(SIMD2(-1,0))
                XCTAssertEqual(s.selectedVehicle,original)
                let first = try XCTUnwrap(s.nav.focus)
                XCTAssertNotEqual(start,first)
                s.moveMenuFocus(SIMD2(0,1))
                layout()
                let second = try XCTUnwrap(s.nav.focus)
                XCTAssertNotEqual(s.selectedVehicle,original)
                s.activateMenuItem()
                XCTAssertEqual(s.nav.focus,start)
                s.moveMenuFocus(SIMD2(-1,0))
                XCTAssertEqual(s.nav.focus,second)
                // Walk all four directions from each reachable control at
                // this size. At 99 minutes only subtraction remains enabled.
                var reached = Set<UUID>(), agenda = [start]
                while let id = agenda.popLast() {
                    if !reached.insert(id).inserted { continue }
                    for direction in [SIMD2(-1,0),SIMD2(1,0),SIMD2(0,-1),SIMD2(0,1)] {
                        // A horizontal press on a value edits it in place.
                        if direction.x != 0 && id != start && id != second && id != first { continue }
                        s.nav.focus = id
                        s.moveMenuFocus(direction)
                        if let next = s.nav.focus { agenda.append(next) }
                    }
                }
                XCTAssertEqual(reached.count,indoor ? 8 : 11,"Garage \(width) indoor \(indoor)")
                s.nav.focus = start
                s.activateMenuItem()
                XCTAssertTrue(s.playing)
                XCTAssertEqual(s.raceFormat,.minutes(99))
                s.leaveEvent()
            }
        }
    }

    @MainActor func testHostedR3RaceRematchAndSettingsAt4K() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil)
        s.source = .usb
        let wheel = s.usb.menuButtons
        wheel.use(vendor:0x346e,product:5,storage:nil)
        let host = NSHostingView(rootView:Dashboard(session:s).frame(width:3840,height:2160))
        host.frame = CGRect(x:0,y:0,width:3840,height:2160)
        var clock = 0.0
        // Keep SwiftUI's preference tree mounted across page replacements.
        let window = NSWindow(contentRect:host.frame,styleMask:.borderless,backing:.buffered,defer:false)
        window.contentView = host
        defer { window.contentView = nil }
        func layout() {
            window.layoutIfNeeded()
            window.displayIfNeeded()
            CATransaction.flush()
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.05))
            host.layoutSubtreeIfNeeded()
        }
        func send(_ usage: UInt32,hat: Int? = nil) {
            for v in [hat ?? 1,hat == nil ? 0 : 8] {
                clock += 0.04
                wheel.receive(page:hat == nil ? 9 : 1,usage:usage,value:v,minimum:0,maximum:hat == nil ? 1 : 7)
                s.handlePad(wheel.state,time:clock,dt:0.04)
                layout()
            }
        }
        func down() { send(0x39,hat:4) }
        layout()
        let trial = try XCTUnwrap(s.nav.focusedFrame)
        down()
        let race = try XCTUnwrap(s.nav.focusedFrame)
        XCTAssertGreaterThan(race.midY,trial.midY)
        send(1)
        XCTAssertEqual(s.eventMode,.race)
        XCTAssertEqual(s.menu.last,.tracks)
        send(2)
        XCTAssertEqual(s.menu.last,.home)
        XCTAssertEqual(s.nav.focusedFrame,race)
        send(1); send(1)
        XCTAssertEqual(s.menu.last,.vehicles)
        send(1)
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertEqual(s.source,.usb)
        send(37)
        XCTAssertEqual(s.menu.last,.pause)
        down(); send(1)
        XCTAssertEqual(s.menu.last,.settings)
        send(2); send(37)
        XCTAssertTrue(s.running)
        XCTAssertTrue(s.menu.isEmpty)
        send(37)
        for _ in s.eventMenuActions.dropFirst() { down() }
        send(1)
        XCTAssertEqual(s.menu.last,.home)
        XCTAssertNotNil(s.lastKartEvent)
        down(); send(1)
        XCTAssertEqual(s.menu.last,.tracks)
        send(1); send(1)
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertTrue(s.playing)
        XCTAssertEqual(s.eventMode,.race)
    }

    @MainActor func testBackFromWheelTuningReturnsToBindingsBeforeSettings() {
        let s = Session.mainMenu(storage:nil)
        s.source = .usb
        s.menu.append(.settings)
        s.settings = true
        s.tuningWheel = true
        var button = PadState()
        button.back = true
        s.handlePad(button,time:1,dt:0.01)
        XCTAssertFalse(s.tuningWheel)
        XCTAssertTrue(s.settings)
        s.handlePad(PadState(),time:1.1,dt:0.01)
        s.handlePad(button,time:1.2,dt:0.01)
        XCTAssertFalse(s.settings)
        XCTAssertEqual(s.menu.last,.settings)
    }
}

extension RigJourneyTests {
    @MainActor func testWheelConfirmationFromKeyboardHomeNeverSelectsGamepad() {
        let s = Session.mainMenu(storage:nil)
        var a = PadState()
        a.confirm = true
        s.handlePad(a,time:1,dt:0.016,wheelConfirm:true)
        XCTAssertEqual(s.source,.keyboard)
        s.handlePad(PadState(),time:2,dt:0.016)
        s.handlePad(a,time:3,dt:0.016)
        XCTAssertEqual(s.source,.gamepad)
    }

    @MainActor func testLockTeachingPersistsAndCancelledMappingDoesNotBlockInputs() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        let s = Session(storage:storage)
        s.source = .usb
        s.settings = true
        s.usb.learn(.brake)
        s.backFromControls()
        XCTAssertNil(s.usb.learning)
        XCTAssertTrue(s.settings)
        s.tuningWheel = true
        s.wheelRange = 900
        s.wheelDeadZone = 0.015
        s.wheelCurve = 0.42
        _ = s.calibratedWheelControls(Controls(steering:0.05))
        s.captureKartLock()
        XCTAssertEqual(s.gain,1)
        _ = s.calibratedWheelControls(Controls(steering:-0.4))
        XCTAssertTrue(s.canCaptureKartLock)
        s.captureKartLock()
        let restored = Session(storage:storage)
        XCTAssertEqual(restored.wheelResponse.lockFraction*restored.wheelRange,360,accuracy:0.001)
        XCTAssertEqual(restored.wheelResponse.apply(Controls(steering:0.4)).steering,1,accuracy:0.001)
        XCTAssertEqual(restored.wheelResponse.apply(Controls(steering:-0.4)).steering,-1,accuracy:0.001)
        XCTAssertEqual(restored.wheelCurve,0.42)
        XCTAssertEqual(restored.wheelDeadZone,0.015)
    }

    @MainActor func testHostedSteeringEditsStayOnTheRowAndRespectBack() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil)
        s.source = .usb
        s.menu.append(.settings)
        s.settings = true
        s.tuningWheel = true
        let host = NSHostingView(rootView:Dashboard(session:s).frame(width:3840,height:2160))
        host.frame = CGRect(x:0,y:0,width:3840,height:2160)
        var time = 0.0
        func layout() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.03))
            host.layoutSubtreeIfNeeded()
        }
        func tap(_ x: Float = 0,_ y: Float = 0,select: Bool = false,back: Bool = false) {
            var p = PadState()
            p.x = x; p.y = y; p.confirm = select; p.back = back
            for input in [p,PadState()] {
                time += 0.045
                s.handlePad(input,time:time,dt:0.045,wheelConfirm:select)
                layout()
            }
        }
        layout()
        XCTAssertEqual(s.nav.focusedAdjustment,"Wheel range")
        tap(select:true)
        tap(-1); tap(-1)
        XCTAssertEqual(s.wheelRange,840)
        tap(back:true)
        XCTAssertTrue(s.tuningWheel)
        XCTAssertNil(s.nav.editing)
        tap(0,-1)
        XCTAssertEqual(s.nav.focusedAdjustment,"Kart lock")
        tap(select:true); tap(-1); tap(-1)
        XCTAssertEqual(s.wheelResponse.lockFraction*s.wheelRange,830,accuracy:0.01)
        tap(0,-1)
        XCTAssertNil(s.nav.editing)
        tap(back:true)
        XCTAssertFalse(s.tuningWheel)
        XCTAssertTrue(s.settings)
    }
}

extension RigJourneyTests {
    @MainActor func testConsumerSettingsCategoriesRestorePadFocus() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.menu.append(.settings)
        let host = NSHostingView(rootView:Dashboard(session:s,preview:true).frame(width:1000,height:700))
        host.frame = CGRect(x:0,y:0,width:1000,height:700)
        var time = 0.0
        // Keep SwiftUI's preference tree mounted across page replacements.
        let window = NSWindow(contentRect:host.frame,styleMask:.borderless,backing:.buffered,defer:false)
        window.contentView = host
        defer { window.contentView = nil }
        func layout() {
            window.layoutIfNeeded()
            window.displayIfNeeded()
            CATransaction.flush()
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.05))
            host.layoutSubtreeIfNeeded()
        }
        func focusedTile() throws -> CGRect {
            // The replacement preference tree can arrive after the release
            // event on a busy host. Wait for presence only, never a match.
            let deadline = ProcessInfo.processInfo.systemUptime + 1
            while s.nav.focusedFrame == nil && ProcessInfo.processInfo.systemUptime < deadline {
                layout()
            }
            return try XCTUnwrap(s.nav.focusedFrame)
        }
        func tap(down: Bool = false,back: Bool = false) {
            var p = PadState()
            p.y = down ? -1 : 0
            p.confirm = !down && !back
            p.back = back
            for value in [p,PadState()] {
                time += 0.06
                s.handlePad(value,time:time,dt:0.06)
                layout()
            }
        }
        layout()
        let controls = try focusedTile()
        tap()
        XCTAssertTrue(s.settings)
        tap(back:true)
        XCTAssertFalse(s.settings)
        XCTAssertEqual(try focusedTile(),controls)
        for page in [GamePage.audio,.assists,.display] {
            tap(down:true)
            let tile = try focusedTile()
            tap()
            XCTAssertEqual(s.menu,[.home,.settings,page])
            XCTAssertNil(s.panel)
            tap(back:true)
            XCTAssertEqual(s.menu,[.home,.settings])
            XCTAssertEqual(try focusedTile(),tile)
        }
        tap(back:true)
        XCTAssertEqual(s.menu,[.home])
    }
}

extension RigJourneyTests {
    @MainActor func testCustomSettingsSwapInPlaceAndKeepRaceLength() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.chooseMeeting()
        s.pickTrack(.kart(.hindmarsh))
        s.enterGarage()
        s.configureMeeting(preset:.custom,rules:.init())
        s.raceFormat = .laps(3)
        let view = NSHostingView(rootView:Dashboard(session:s).frame(width:1000,height:700))
        view.frame = CGRect(x:0,y:0,width:1000,height:700)
        func settle() {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.06))
            view.layoutSubtreeIfNeeded()
        }
        func move(_ x:Int,_ y:Int) {
            s.moveMenuFocus(SIMD2(x,y))
            settle()
        }
        settle()
        let start = try XCTUnwrap(s.nav.focus)
        for _ in 0..<4 { move(0,-1) }
        move(1,0)
        move(1,0)
        XCTAssertEqual(s.raceFormat,.laps(5))
        move(0,-1)
        move(0,-1)
        let edit = try XCTUnwrap(s.nav.focus)
        move(1,0)
        XCTAssertTrue(s.editingRules)
        XCTAssertEqual(s.nav.focus,edit)
        move(0,1)
        move(1,0)
        XCTAssertEqual(s.meeting?.customRules?.qualifier,.three)
        move(0,-1)
        move(-1,0)
        XCTAssertFalse(s.editingRules)
        for _ in 0..<6 { move(0,1) }
        XCTAssertEqual(s.nav.focus,start)
        XCTAssertEqual(s.raceFormat,.laps(5))
        XCTAssertEqual(s.meeting?.customRules?.qualifier,.three)
    }
}
