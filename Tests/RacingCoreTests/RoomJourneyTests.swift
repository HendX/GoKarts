import RacingCore
import SwiftUI
import XCTest
@testable import Apex

final class RoomJourneyTests: XCTestCase {
    @MainActor func testWheelTapsThroughCodeAndMissingServerAt4K() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil)
        s.source = .usb
        let wheel = s.usb.menuButtons
        wheel.use(vendor:0x346e,product:5,storage:nil)
        let defaults = try XCTUnwrap(UserDefaults(suiteName:UUID().uuidString))
        defaults.set("",forKey:"apex.roomServer")
        defer { defaults.removeObject(forKey:"apex.roomServer") }
        let host = NSHostingView(rootView:Dashboard(session:s).defaultAppStorage(defaults).frame(width:3840,height:2160))
        host.frame = CGRect(x:0,y:0,width:3840,height:2160)
        var clock = 0.0
        func layout() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.035))
            host.layoutSubtreeIfNeeded()
        }
        func tap(_ usage: UInt32,hat: Int? = nil) {
            // Both HID reports arrive before the next displayed frame.
            for v in [hat ?? 1,hat == nil ? 0 : 8] {
                clock += 0.003
                wheel.receive(page:hat == nil ? 9 : 1,usage:usage,value:v,minimum:0,maximum:hat == nil ? 1 : 7,now:clock)
            }
            for _ in 0..<2 {
                clock += 1.0/60
                let pad = wheel.nextFrame(now:clock)
                s.handlePad(pad,time:clock,dt:1.0/60,wheelConfirm:pad.confirm)
            }
            layout()
        }
        s.openOnlineMenu()
        layout()
        tap(0x39,hat:4); tap(1)
        XCTAssertEqual(s.online.panel,.join)
        tap(0x39,hat:2)
        for _ in 0..<12 { tap(1) }
        XCTAssertEqual(s.online.entry,"111111111111")
        let join = try XCTUnwrap(s.nav.focusedFrame)
        tap(1)
        XCTAssertEqual(s.online.panel,.codeServer,s.online.status)
        tap(2)
        XCTAssertEqual(s.online.panel,.join)
        XCTAssertEqual(s.online.entry,"111111111111")
        XCTAssertEqual(s.nav.focusedFrame,join)
        tap(2)
        XCTAssertEqual(s.online.panel,.main)
        XCTAssertEqual(s.online.phase,.idle)
    }

    @MainActor func testCodeAndInvitePasteNeverConnectWithoutConfirmation() throws {
        let s = Session.mainMenu(storage:nil)
        s.openOnlineMenu()
        s.pasteRoom("  b23x-8w7v-mhr9\n")
        XCTAssertEqual(s.online.panel,.join)
        XCTAssertEqual(s.online.entry,"B23X8W7VMHR9")
        s.online.erase()
        s.pasteRoom("not a code")
        XCTAssertEqual(s.online.entry,"B23X8W7VMHR")
        XCTAssertFalse(s.online.status.isEmpty)
        s.online.enter("9")
        XCTAssertTrue(s.online.status.isEmpty)
        let invite = try XCTUnwrap(RaceInvite(code:RoomCode(),server:"https://grid.example.org"))
        s.pasteRoom(invite.url.absoluteString)
        XCTAssertEqual(s.online.panel,.invite(invite))
        XCTAssertEqual(s.online.phase,.idle)
        XCTAssertNil(s.online.write)
    }
}
