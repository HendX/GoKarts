// Mac host projection of the production SwiftUI views. The optional input check invokes the real Mac title action.
import SwiftUI
import RacingCore
@testable import Apex

@MainActor private final class LaunchPhase: ObservableObject {
    @Published var value: ScenePhase = .inactive
}

private struct TitleHost: View {
    @ObservedObject var phase: LaunchPhase
    let session: Session
    let begin: () -> Void
    var body: some View {
        StartScreen(session:session,begin:begin).frame(width:900,height:600).environment(\.scenePhase,phase.value)
    }
}

@main struct StageReview {
    // Exercise the actual Mac action installed by the shared title, including
    // repeated activation during the pass. Pixel captures alone cannot prove gating.
    @MainActor static func checkTitleInput() {
        _ = NSApplication.shared
        let session = Session.mainMenu(storage:nil,features:.shipping)
        var entered = 0
        let phase = LaunchPhase()
        let host = NSHostingView(rootView:TitleHost(phase:phase,session:session,begin:{ entered += 1 }))
        func press(_ down: Bool) {
            var pad = PadState()
            pad.confirm = down
            session.handlePad(pad,time:ProcessInfo.processInfo.systemUptime,dt:1/60)
        }
        let win = NSWindow(contentRect:NSRect(x:-5000,y:-5000,width:900,height:600),styleMask:.borderless,backing:.buffered,defer:false)
        win.contentView = host
        win.orderBack(nil)
        func pump(_ seconds: Double) { RunLoop.main.run(until:Date().addingTimeInterval(seconds)) }
        pump(0.35)
        precondition(session.introAdvance != nil)
        press(true)
        press(false)
        phase.value = .active
        pump(0.2)
        press(true)
        for _ in 0..<12 {
            pump(0.22)
            press(false)
            press(true)
        }
        print("Early",entered)
        precondition(entered==0)
        pump(1.1)
        press(true)
        precondition(entered==0)
        press(false)
        press(true)
        print("Ready",entered)
        precondition(entered==1)
        win.orderOut(nil)
    }

    @MainActor static func main() throws {
        if CommandLine.arguments.contains("--input") { checkTitleInput() }
        let output = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let track = EventTrack.kart(.hindmarsh)
        let circuit = track.circuit(reverse:false,terrain:nil)
        let stages: [(String,SessionStage)] = [
            ("emptyload",.loading),("loading",.loading),
            ("failure",.interrupted("Unable to load circuit")),
            ("longerror",.interrupted("Unable to save this result. Your previous checkpoint is unchanged.")),
            ("classifying",.classifying("Heat 2"))
        ]
        for (name,w,h) in [("compact",568,320),("phone",844,390),("large",932,430),
                           ("tablet",1194,834),("handheld",1280,800),("small",1000,700),
                           ("mac",1920,1080),("tele",1920,1080),("uhd",3840,2160),("wide",3440,1440)] {
            let size = CGSize(width:w,height:h)
            let m = SessionStageLayout(size)
            precondition(m.action >= 44 && m.column+2*m.inset <= size.width)
            precondition(!m.showsMap || m.column+3*m.inset+170 <= size.width)
            precondition(m.logo+m.heading*1.4+m.body*2+5*m.gap+m.action+m.inset+m.footer <= size.height)
            @MainActor func capture(_ key:String,_ view:some View) throws {
                try autoreleasepool {
                    let frame = view.frame(width:size.width,height:size.height)
                        .environment(\.colorScheme,.dark)
                    let renderer = ImageRenderer(content:frame)
                    renderer.scale = name == "phone" ? 2 : 1
                    guard let cg = renderer.cgImage, cg.width == Int(size.width*renderer.scale),
                          cg.height == Int(size.height*renderer.scale),
                          let data = NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
                    else { fatalError("Invalid frame: \(name)-\(key)") }
                    try data.write(to:output.appendingPathComponent("\(name)-\(key).png"))
                }
            }
            try capture("title",FinishTitle(time:3.2))
            if name == "small" || name == "phone" {
                try capture("pass",FinishTitle(time:1.35))
                try capture("settling",FinishTitle(time:2.68))
            }
            if ["compact","phone","tablet","tele","uhd"].contains(name) {
                var field = SprintRace(Lap(circuit,.electric),opponents:7,qualifying:true)
                // Match the forward Hindmarsh review podium, retaining one
                // no-time entry to check the last row on compact displays.
                let times: [Float?] = [33.671,33.785,nil,34.710,33.419,31.883,32.556]
                for i in field.entrants.indices {
                    field.entrants[i].returning = true
                    field.entrants[i].flaggedBest = times[i]
                    field.entrants[i].returned = i < 3
                }
                try capture("pitcount",ZStack {
                    Color.base
                    CircuitLivery()
                    SessionStageView(stage:.classifying("Qualifying"),track:track,circuit:circuit,
                                     exit:{},preview:true,grid:field.provisionalGrid(.make(.grandPrix,opponents:7),best:30.455))
                })
            }
            for (key,stage) in stages {
                try capture(key,ZStack {
                    Color.base
                    CircuitLivery()
                    SessionStageView(stage:stage,track:track,circuit:["loading","classifying"].contains(key) ? circuit : nil,exit:{},preview:true)
                })
            }
            print(name,w,h,m.action,m.showsMap)
        }
    }
}
