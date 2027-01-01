import SwiftUI
import RacingCore
@testable import Apex

@main enum PresentationReview {
    @MainActor static func main() throws {
        let dir = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let s = Session.mainMenu(storage:nil,features:GameFeatures(edition:.circuitPreview))
        s.nav.showPadHints = true
        @MainActor func shot(_ key: String) throws {
            try autoreleasepool {
                let view = Dashboard(session:s,preview:true).frame(width:1000,height:700).preferredColorScheme(.dark)
                let renderer = ImageRenderer(content:view)
                guard let cg = renderer.cgImage,
                      let data = NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to:dir.appendingPathComponent(key+".png"))
            }
        }
        try shot("00-home")
        s.chooseMode(.race)
        s.pickTrack(.kart(.hindmarsh))
        try shot("01-track")
        s.enterGarage()
        s.raceFormat = .laps(3)
        try shot("02-garage")
        s.startEvent()
        s.fieldSeed = 78
        s.restartEvent()
        // Optional previous reference in a disposable profile. Keep the real
        // player's best, purchases, rewards and preferences untouched.
        let suite = "PresentationReview-"+UUID().uuidString
        let store = UserDefaults(suiteName:suite)!
        defer { store.removePersistentDomain(forName:suite) }
        if CommandLine.arguments.contains("--record") {
            var baseline = LapRecords()
            baseline.insert(TimedLap(time:29,sectors:[10,9,10]))
            store.set(try PropertyListEncoder().encode(baseline),forKey:"apex.trial.v2."+s.course.lap.timingCombo+".times")
            s.trial = TimeTrial(s.drive,pace:.solo,storage:store,race:true)
        }
        var count = 0
        var earned = false
        for i in 0..<14400 where s.menu.isEmpty {
            guard let race = s.raceEvent else { throw CocoaError(.fileReadUnknown) }
            if [10,70,130,190,240].contains(i) { try shot("0\(3+i/60)-grid") }
            s.advanceDrive(1/60,ReviewPilot.command(s.drive,race),digital:false)
            if !earned && s.trial.reward != nil && s.drive.elapsed > 3.4 && s.menu.isEmpty {
                earned = true
                try shot("09-reward")
            }
            if s.drive.laps > count && s.menu.isEmpty && s.drive.elapsed > 0.35 {
                count = s.drive.laps
                try shot("0\(7+count)-lap")
            }
        }
        guard s.menu.last == .finish, let finish = s.raceEvent?.playerFinish else { throw CocoaError(.fileReadUnknown) }
        print("Finish",finish,s.drive.laps)
        try shot("10-flag")
        let start = ProcessInfo.processInfo.systemUptime
        for i in 0..<1800 where s.raceEvent?.entrants.contains(where: { $0.finish == nil }) == true {
            s.tick(start+Double(i)/60,pollPad:false)
        }
        try shot("11-classified")
        s.restartEvent()
        try shot("12-restart")
        var samples = [Float](), voice = EffectVoice()
        for cue: SoundCue in [.browse,.browse,.confirm,.countdown,.green,.sector,.lap,.bestLap,.finish] {
            voice.trigger(cue)
            for _ in 0..<(cue == .browse ? 6700 : 30000) { samples.append(voice.sample()) }
        }
        try samples.withUnsafeBytes { try Data($0).write(to:dir.appendingPathComponent("cues.f32")) }
    }
}
