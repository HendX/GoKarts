import Foundation
#if os(Windows)
import EmuXInput
#endif

// XINPUT_GAMEPAD bit positions. Keep steering separate from D-pad navigation.
struct XboxSample {
    let pad: PadState
    let steering, gas, brake: Float

    init(_ buttons: UInt16, x: Int16 = 0, y: Int16 = 0, lt: UInt8 = 0, rt: UInt8 = 0) {
        func button(_ mask: UInt16) -> Bool { buttons & mask != 0 }
        func axis(_ value: Int16) -> Float { Float(value)/(value < 0 ? 32768 : 32767) }
        func pedal(_ raw: UInt8) -> Float { max(0,(Float(raw)/255-0.02)/0.98) }
        steering = axis(x)
        gas = pedal(rt)
        brake = pedal(lt)
        var p = PadState()
        p.confirm = button(0x1000)
        p.back = button(0x2000)
        p.downshift = button(0x4000)
        p.upshift = button(0x8000)
        p.menu = button(16)
        p.view = button(32)
        p.left = button(256)
        p.right = button(512)
        p.lt = Float(lt)/255 > 0.55
        p.rt = Float(rt)/255 > 0.55
        if buttons & 15 != 0 {
            p.x = (button(8) ? 1 : 0) - (button(4) ? 1 : 0)
            p.y = (button(1) ? 1 : 0) - (button(2) ? 1 : 0)
        } else {
            p.x = steering
            p.y = axis(y)
        }
        pad = p
    }

    static func checkMapping() {
        var repeatState = PadDirection()
        let held = XboxSample(2,x:.min,y:.max,rt:255)
        precondition(held.steering == -1 && held.gas == 1 && held.brake == 0)
        precondition(held.pad.x == 0 && held.pad.y == -1 && held.pad.rt)
        precondition(repeatState.movement(x:0,y:held.pad.y,time:0) == SIMD2(0,1))
        precondition(repeatState.movement(x:0,y:-1,time:0.35) == nil)
        precondition(repeatState.movement(x:0,y:-1,time:0.37) == SIMD2(0,1))
        repeatState.waitForNewDirection(held.pad)
        precondition(repeatState.movement(x:0,y:-1,time:2) == nil)
        precondition(repeatState.movement(x:0,y:0,time:2.01) == nil)
        let right = XboxSample(0x1110,x:.max,lt:255)
        precondition(right.pad.confirm && !right.pad.back && right.pad.menu && right.pad.left)
        precondition(right.brake == 1 && right.gas == 0 && right.pad.lt)
        precondition(repeatState.movement(x:right.pad.x,y:0,time:2.02) == SIMD2(1,0))
        let b = XboxSample(0x2220)
        precondition(b.pad.back && !b.pad.confirm && b.pad.view && b.pad.right)
    }

    #if os(Windows)
    static func probe() -> Bool {
        // No vibration, writes or purchases. Require a fresh press on each page.
        let prompts = ["D-pad down","D-pad up","Stick left","Stick right","A","B",
                       "LB","RB","Accelerate (RT)","Brake (LT)","Menu"]
        let start = ProcessInfo.processInfo.systemUptime
        var slot: UInt32?
        var step = 0, armed = false
        var repeatState = PadDirection()
        print("Connect one controller. Release all inputs between steps.")
        while ProcessInfo.processInfo.systemUptime - start < 120 {
            var raw = EmuPadSample()
            if slot == nil {
                slot = (UInt32(0)..<4).first { emuReadPad($0,&raw) != 0 }
                if slot == nil { Thread.sleep(forTimeInterval:0.5); continue }
                print("Connected",slot!,"—",prompts[step])
            }
            guard emuReadPad(slot!,&raw) != 0 else {
                print("Disconnected. Reconnect and release controls.")
                slot = nil
                armed = false
                continue
            }
            let s = XboxSample(raw.buttons,x:raw.x,y:raw.y,lt:raw.brake,rt:raw.throttle)
            let p = s.pad
            let d = repeatState.movement(x:p.x,y:p.y,time:ProcessInfo.processInfo.systemUptime)
            if raw.buttons == 0 && max(abs(p.x),abs(p.y)) < 0.35 && max(s.gas,s.brake) < 0.05 {
                armed = true
            }
            let match = [raw.buttons & 2 != 0 && d?.y == 1,raw.buttons & 1 != 0 && d?.y == -1,
                         s.steering < -0.55 && d?.x == -1,s.steering > 0.55 && d?.x == 1,
                         p.confirm,p.back,p.left,p.right,s.gas > 0.8,s.brake > 0.8,p.menu]
            if armed && match[step] {
                step += 1
                if step == prompts.count { print("Xbox input passed"); return true }
                armed = false
                print("Next",prompts[step])
            }
            Thread.sleep(forTimeInterval:0.008)
        }
        print("Timed out at",prompts[step])
        return false
    }
    #endif
}

/// Input adapter for the shared venue screen. Start disarmed so the
/// confirmation that opened the screen cannot also launch the highlighted race.
struct XboxBrowser {
    var menu: VenueMenu
    private var direction = PadDirection()
    private var previous: PadState?
    init(_ entries:[VenueEntry],layout:String) { menu = VenueMenu(entries,layout:layout) }
    mutating func disconnected() { previous = nil; direction = PadDirection() }
    @discardableResult mutating func read(_ sample:XboxSample,at time:Double) -> VenueMenu.Result {
        let pad = sample.pad
        guard let old = previous else {
            if !pad.confirm && !pad.back && !pad.left && !pad.right && max(abs(pad.x),abs(pad.y)) < 0.4 { previous = pad }
            return .stay
        }
        previous = pad
        if pad.back && !old.back { direction.waitForNewDirection(pad); return menu.send(.back) }
        if pad.confirm && !old.confirm { direction.waitForNewDirection(pad); return menu.send(.confirm) }
        if pad.left != pad.right && (pad.left && !old.left || pad.right && !old.right) {
            direction.waitForNewDirection(pad)
            return menu.send(.cycle(.state,pad.left ? -1 : 1))
        }
        if let step = direction.movement(x:pad.x,y:pad.y,time:time) { return menu.send(.move(step.x,step.y)) }
        return .stay
    }

    var caption: String {
        let titles = menu.visible.map { $0.key == menu.preview ? "["+$0.title+"]" : $0.title }
        let filters = menu.filters.map { f in
            (menu.filter == f ? "> " : "")+f.rawValue+" "+(menu.choices[f] ?? "All")
        }
        return filters.joined(separator:"  ")+"\n"+titles.joined(separator:"  ")+"\n"+(menu.choosingLayout ? "> " : "")+(menu.layout ?? "")
    }

}

/// The XInput probe continues from circuit confirmation to a custom event.
/// Neutral input is mandatory at screen boundaries, including after reconnect.
struct XboxEventFlow {
    var browser: XboxBrowser
    private(set) var rules = RaceMeeting.Rules()
    private(set) var editing = false
    private(set) var focus = 0
    private let fields = RaceMeeting.Rules.Field.allCases
    private var direction = PadDirection()
    private var previous: PadState?

    init(_ entries: [VenueEntry], layout: String) {
        browser = XboxBrowser(entries,layout:layout)
    }

    mutating func disconnected() {
        browser.disconnected()
        previous = nil
        direction = PadDirection()
    }

    @discardableResult mutating func read(_ input: XboxSample, at time: Double) -> VenueMenu.Result {
        if !editing {
            let action = browser.read(input,at:time)
            if case .select = action {
                editing = true
                disconnected()
                return .stay
            }
            return action
        }
        let pad = input.pad
        guard let prior = previous else {
            if !pad.back && !pad.confirm && max(abs(pad.x),abs(pad.y)) < 0.4 { previous = pad }
            return .stay
        }
        previous = pad
        if pad.back && !prior.back {
            editing = false
            disconnected()
        } else if pad.confirm && !prior.confirm {
            direction.waitForNewDirection(pad)
            if focus == fields.count, let key = browser.menu.layout { return .select(key) }
            if fields.indices.contains(focus) { rules = rules.choices(fields[focus]).step(1) }
        } else if let move = direction.movement(x:pad.x,y:pad.y,time:time) {
            if move.y != 0 { focus = min(fields.count,max(0,focus+move.y)) }
            else if fields.indices.contains(focus) { rules = rules.choices(fields[focus]).step(move.x) }
        }
        return .stay
    }

    var caption: String {
        guard editing else { return browser.caption }
        let event = RaceMeeting.make(.custom,rules:rules)
        var lines = ["Race Event  /  "+(browser.menu.layout ?? "")]
        for (index,field) in fields.enumerated() {
            let row = rules.choices(field)
            lines.append((focus == index ? "> " : "  ")+field.rawValue+"  "+row.titles[row.selected])
        }
        lines.append((focus == fields.count ? "> " : "  ")+"Done")
        lines.append(event.rounds.map(\.title).joined(separator:"  /  "))
        lines.append(event.pointsSummary)
        return lines.joined(separator:"\n")
    }

    #if os(Windows)
    mutating func browse() -> Bool {
        print("Venue check. D-pad to move, Up for options, A to select, B to return. Edit rules with left/right, then select Done.")
        var last = "", slot: UInt32?
        let clock = ProcessInfo.processInfo
        let end = clock.systemUptime+120
        while clock.systemUptime < end {
            Thread.sleep(forTimeInterval:0.01)
            var raw = EmuPadSample()
            if slot == nil { slot = (UInt32(0)..<4).first { emuReadPad($0,&raw) != 0 } }
            guard let id = slot, emuReadPad(id,&raw) != 0 else {
                if slot != nil { disconnected(); slot = nil; print("Reconnect and release controls") }
                continue
            }
            let input = XboxSample(raw.buttons,x:raw.x,y:raw.y,lt:raw.brake,rt:raw.throttle)
            switch read(input,at:clock.systemUptime) {
            case .exit: return false
            case .select(let key): print("Selected",key); return true
            case .stay: break
            }
            let frame = caption
            if frame != last { print(frame); last = frame }
        }
        return false
    }
    #endif
}
