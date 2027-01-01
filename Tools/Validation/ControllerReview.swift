import SwiftUI
import RacingCore
@testable import Apex

/// Hosted menu graph, using the enabled controls emitted by the real view.
/// Never activate a commerce action, write a profile or drive an input device.
@main enum ControllerReview {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let path = URL(fileURLWithPath:CommandLine.arguments[1])
        let width = CGFloat(Int(CommandLine.arguments.dropFirst(2).first ?? "") ?? 1000)
        let height = CGFloat(Int(CommandLine.arguments.dropFirst(3).first ?? "") ?? 700)
        let s = Session.mainMenu(storage:nil,features:GameFeatures(edition:.circuitPreview))
        if CommandLine.arguments.count <= 4 { s.chooseInput(.gamepad) }
        s.nav.showPadHints = true
        let host = NSHostingView(rootView:Dashboard(session:s).frame(width:width,height:height))
        host.frame = CGRect(x:0,y:0,width:width,height:height)
        let window = NSWindow(contentRect:host.frame,styleMask:.borderless,backing:.buffered,defer:false)
        window.contentView = host
        defer { window.contentView = nil }
        var clock = 0.0
        func layout() {
            window.layoutIfNeeded()
            window.displayIfNeeded()
            CATransaction.flush()
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.05))
            host.layoutSubtreeIfNeeded()
        }
        func press(_ keys: String, settle: Bool = true) {
            for k in keys {
                var p = PadState()
                p.menu = k == "M"
                p.confirm = k == "A"; p.back = k == "B"
                p.x = k == "L" ? -1 : k == "R" ? 1 : 0
                p.y = k == "U" ? 1 : k == "D" ? -1 : 0
                p.upshift = k == "Y"
                p.right = k == ">"
                s.handlePad(p,time:clock,dt:1/60)
                s.handlePad(PadState(),time:clock+0.02,dt:1/60)
                clock += settle ? 0.15 : 0.033
                if !settle { continue }
                layout()
                if s.nav.focusedFrame == nil && s.studioCommand == nil && !s.menu.isEmpty && s.menu != [.finish] && s.menu != [.pause] { print("Pending",k,s.menu) }
                for _ in 0..<6 where s.nav.focusedFrame == nil && s.studioCommand == nil { layout() }
            }
        }
        if let arg = CommandLine.arguments.dropFirst(4).first {
            guard let preset = RaceMeeting.Preset(rawValue:arg) else { fatalError("Unknown preset") }
            layout()
            press("DDAA")
            precondition(s.menu.last == .vehicles && s.meeting?.preset == .cup)
            press("UUUUUU")
            switch preset {
            case .sprint: press("LA")
            case .cup: break
            case .grandPrix: press("RA")
            case .custom: press("RRA")
            }
            precondition(s.meeting?.preset == preset)
            press("DDDDDDA")
            precondition(s.playing && s.source == .gamepad)
            let initial = s.meeting!
            print("Event",arg,s.eventTrack.consumerTitle,initial.drivers)
            press("M")
            precondition(s.menu == [.pause])
            press("DA")
            precondition(s.menu.last == .settings)
            press("BB")
            precondition(s.menu.isEmpty && s.playing)
            for index in initial.rounds.indices {
                let m = s.meeting!
                precondition(m.index == index && m.drivers == initial.drivers && m.grid == s.raceEvent?.startingOrder)
                // Drive the player through the normal gamepad physics path.
                // Never inject finishes, a clock expiry or classification.
                for _ in 0..<(60*300) {
                    if !s.playing { break }
                    let race = s.raceEvent!
                    // Leave a gap from the back row and avoid holding the
                    // brake through a stop, which selects reverse on a rental.
                    var input = race.countdown > 0 || (m.grid.last == 27 && race.time < 1.5)
                        ? Controls() : ReviewPilot.command(s.drive,race)
                    if s.drive.pose.speed < 1 { input.brake = 0 }
                    s.advanceDrive(1/60,input,digital:false)
                }
                print(m.rounds[index].title,m.grid,s.drive.laps,s.drive.distanceRun,s.raceEvent!.time,s.menu)
                precondition(s.menu == [.finish] && s.raceEvent?.playerFinish != nil)
                layout()
                let final = index+1 == initial.rounds.count
                if !final { press("A") }
                for _ in 0..<1600 {
                    if s.menu != [.finish] || (s.classifiedMeeting != nil && !s.nextRoundQueued) { break }
                    clock += 1/60
                    s.tick(clock,pollPad:false)
                }
                if final {
                    precondition(s.classifiedMeeting?.complete == true)
                    print("Standings",s.classifiedMeeting!.standings)
                    press("DA")
                    precondition(s.menu == [.home] && s.meeting == nil)
                } else {
                    precondition(s.playing && s.meeting?.index == index+1,"A did not advance the session")
                }
            }
            precondition(s.nav.homeShot == .event)
            press("A")
            precondition(s.menu.last == .tracks && s.meeting != nil)
            print("Race Event reopened",s.menu)
            return
        }
        var html = """
        <!doctype html><meta charset="utf-8"><title>Controller review</title>
        <style>body{background:#08251e;color:#fff2d9;font:17px system-ui;margin:4%}
        a{color:#50e5ce;text-decoration:none;padding:4px} td,th{padding:5px 14px}
        tr:target,.first{background:#654420}.missing{background:#b52d22}table{background:#081714}</style>
        <h1>Emu Karts · directional links</h1>
        <p>Choose a number to follow an arrow. Amber shows the initial target or the link destination. Red indicates a target unreachable by directions. Each link starts with fresh row memory.</p>
        """
        var failed = [String]()
        func graph(_ name:String) {
            layout()
            // Inspect a snapshot so following graph edges cannot move a real
            // selector, scroll live content or invoke a transaction.
            var items = Mirror(reflecting:s.nav).children.compactMap { $0.value as? [PadTarget] }.first ?? []
            for i in items.indices { items[i].highlight = nil }
            guard let start = items.firstIndex(where:{$0.id == s.nav.focus}) else {
                fatalError("No initial focus on \(name)")
            }
            let directions: [SIMD2<Int>] = [.init(-1,0),.init(1,0),.init(0,-1),.init(0,1)]
            let links = items.map { item in
                directions.map { d in
                    let nav = PadNavigator()
                    nav.install(items)
                    nav.focus = item.id
                    nav.step(d)
                    return items.firstIndex { $0.id == nav.focus }!
                }
            }
            var seen = Set([start]), pending = [start]
            while let node = pending.popLast() {
                for n in links[node] where seen.insert(n).inserted { pending.append(n) }
            }
            if seen.count != items.count { failed.append(name) }
            print(name,seen.count,"of",items.count,"start",start)
            html += "<h2>\(name)</h2><table><tr><th>ID<th>Row or position<th>←<th>→<th>↑<th>↓</tr>"
            for (i,item) in items.enumerated() {
                let label = item.homeShot.map { String(describing:$0) } ?? item.listIndex.map { "Track \($0+1)" } ??
                    (item.row.flatMap { UUID(uuidString:$0) == nil ? $0 : nil } ?? "x \(Int(item.rect.midX)) y \(Int(item.rect.midY))")
                let style = !seen.contains(i) ? "missing" : i == start ? "first" : ""
                html += "<tr id='\(name)\(i)' class='\(style)'><td>\(i)<td>\(label)"
                for j in links[i] { html += i == j ? "<td>–" : "<td><a href='#\(name)\(j)'>\(j)</a>" }
                html += "</tr>"
            }
            html += "</table>"
        }
        graph("Home")
        press("A"); graph("Circuits")
        press("RLA"); graph("Trial")
        press("UUUA"); graph("Kart")
        press("BBBD"); press("AA"); graph("Quick")
        press("BBDAA"); graph("Event")
        press("UUUUUURRA")
        graph("Custom")
        press("BBD")
        print("Studio entry",s.nav.homeShot)
        press("A"); print("Studio active",s.studioCommand != nil)
        press(">ARBYBB")
        print("Studio return",s.nav.homeShot,s.studioCommand == nil)
        press("DA"); graph("Settings")
        press("A"); graph("Controls")
        // Issue Down before the first layout on return from Controls.
        press("B",settle:false)
        press("DA")
        precondition(s.menu.last == .audio,"Lost Down immediately after Back")
        graph("Audio")
        press("BDA"); graph("Assists")
        press("BDA"); graph("Display")
        try html.write(to:path,atomically:true,encoding:.utf8)
        precondition(failed.isEmpty,"Unreachable targets on \(failed)")
    }
}
