import AppKit
import Foundation
import os
import simd
import QuartzCore
import RacingCore
import SwiftUI

/// A session-local timeline shared by the game, USB and audio control queues.
final class DiagnosticHistory {
    let origin = ProcessInfo.processInfo.systemUptime
    private let entries = OSAllocatedUnfairLock(initialState:[(Double,String)]())

    func record(_ message: String) {
        entries.withLock {
            if $0.count == 40 { $0.removeFirst() }
            $0.append((ProcessInfo.processInfo.systemUptime-origin,message))
        }
    }

    func lines() -> [String] {
        let snapshot = entries.withLock { $0 }
        return snapshot.map { String(format:"+%.1fs  %@",$0.0,$0.1) }
    }
}

/// Keep the most recent driving intervals when the player opens the menus.
final class DriveDiagnostics {
    private var frames = 0
    private var duration = 0.0
    private var longest = 0.0
    private var lastFrame: Double?
    private(set) var lines = [String]()

    static func contactLine(_ drive: Drive) -> String {
        guard let w = drive.kartReadout else { return "" }
        return String(format:"\n  %.1f m · yaw %+.2f rad/s · sideslip %+.1f° · model aligning %+.1f%% · tread \(SpeedDisplay.current.rawValue) FL/FR/axle %.1f/%.1f/%.1f · rear L/R slip %+.1f/%+.1f%% load %.0f/%.0f N",
                      drive.pose.station,drive.yawRate,drive.sideslip*180/Float.pi,100*w.aligning,
                      SpeedDisplay.current.factor*w.frontLeft,SpeedDisplay.current.factor*w.frontRight,SpeedDisplay.current.factor*w.rearTread,
                      100*w.rearRatio.x,100*w.rearRatio.y,w.rearLoad.x,w.rearLoad.y)
    }

    func frame(at time: Double, interval: Double, sample: () -> String) {
        guard interval > 0, interval.isFinite else { return }
        if let lastFrame, time-lastFrame > interval+0.1 { frames = 0; duration = 0; longest = 0 }
        lastFrame = time
        frames += 1
        duration += interval
        longest = max(longest,interval)
        guard duration >= 0.5 || lines.isEmpty else { return }
        if lines.count == 12 { lines.removeFirst() }
        lines.append(String(format:"+%.1fs  %.0f fps, max %.0fms  ",time,Double(frames)/duration,longest*1000)+sample())
        frames = 0; duration = 0; longest = 0
    }
}

/// The audio callback only attempts a nonblocking update once per buffer.
final class AudioPlaybackMeter {
    private struct State {
        var route = "waiting for device", path = "pending"
        var callbacks = 0, rejected = 0
        var lastStatus: OSStatus = 0
        var last: Double?, lastSignal: Double?
        var peak = SIMD2<Float>.zero
    }
    private let state = OSAllocatedUnfairLock(initialState:State())

    func reset() { state.withLock { $0 = State() } }
    func select(route: String) { state.withLock { $0.route = route } }
    func select(path: String) {
        state.withLock { let route = $0.route; $0 = State(route:route,path:path) }
    }

    func buffer(peak: SIMD2<Float>, status: OSStatus) {
        _ = state.withLockIfAvailable {
            $0.callbacks += 1
            $0.lastStatus = status
            let now = CACurrentMediaTime()
            $0.last = now
            if status != noErr { $0.rejected += 1; return }
            $0.peak = simd_max($0.peak,peak)
            if max(peak.x,peak.y) > 0.0001 { $0.lastSignal = now }
        }
    }

    var receivingAudio: Bool {
        state.withLock { data in
            data.lastStatus == noErr && data.last.map { CACurrentMediaTime()-$0 < 1 } == true
        }
    }

    var summary: String {
        let data = state.withLock { $0 }
        let now = CACurrentMediaTime()
        func age(_ stamp: Double?) -> String { stamp.map { String(format:"%.1fs ago",max(0,now-$0)) } ?? "never" }
        return "\(data.route) · \(data.path) · game PCM 48000 Hz stereo\n" +
            "Playback callbacks observed \(data.callbacks), last \(age(data.last)), rejected \(data.rejected), last status \(data.lastStatus)\n" +
            String(format:"Submitted peak L/R %.1f%% / %.1f%%, last signal %@",100*data.peak.x,100*data.peak.y,age(data.lastSignal))
    }
}

extension Session {
    func diagnosticReport() -> String {
        let d = lab?.run.drive ?? drive
        let sys = ProcessInfo.processInfo
        let seconds = sys.systemUptime-history.origin
        let f = usb.feedback
        let window = NSApp?.mainWindow
        let pixels = window?.contentView.map { $0.convertToBacking($0.bounds).size }
        let windowText = pixels.map { "\(Int($0.width))×\(Int($0.height)) px" } ?? "unknown"
        var system = utsname()
        uname(&system)
        let model = withUnsafeBytes(of:&system.machine) { String(decoding:$0.prefix(while:{ $0 != 0 }),as:UTF8.self) }
        let lines = [
            "Emu Karts · "+GameMenu.buildLabel,
            "macOS \(sys.operatingSystemVersionString) · \(model) · \(sys.physicalMemory >> 30) GiB · window \(windowText)",
            String(format:"Session %.1fs · %@ · menu %@ · running %@ · foreground %@",seconds,eventMode?.rawValue ?? "Free play",
                   menu.last.map { String(describing:$0) } ?? "closed",String(running),String(NSApp?.isActive == true)),
            "\(EventTrack.model(d.lap.track).consumerTitle) · \(d.lap.vehicle.rawValue) · \(d.lap.track.conditions.weather.rawValue) · \(d.lap.track.conditions.tyres.rawValue) · lap \(d.laps+1)",
            "Camera \((lab?.camera ?? camera).rawValue) · HUD \(hudSize.rawValue) / \(hudHeight.rawValue)",
            RenderTelemetry.shared.report,
            "Online \(online.phase) · seats \(online.seats.count) · RTT \(online.roundTripMS.map { String($0)+" ms" } ?? "unmeasured")",
            "\nControls · "+source.rawValue,
            "Gamepads \(padCount) · rumble \(rumbleStrength.rawValue) · USB input valid \(usb.inputsValid)",
            usb.bindingReport,
            "Physics · "+(d.fourContact ? "experimental four-contact" : "calibrated")+" · pedals "+(d.directPedals ? "direct" : "filtered"),
            String(format:"Wheel range %.0f° · ",wheelRange)+(gain < 1 ? "partial lock" : String(format:"full lock over %.0f°",wheelRange*wheelResponse.lockFraction)),
            String(format:"Wheel gain %.2f · dead zone %.1f%% · curve %.0f%% · full brake at %.0f%% · progressive brake %@",
                   gain,100*wheelDeadZone,100*wheelCurve,100*fullBrakeTravel,String(progressiveWheelBrake)),
            f.profile == .column ? String(format:"Column gain %.2f×",f.columnGain)
                : String(format:"Classic centre weight %.0f%% · all-speed boost +%.0f%% · low-speed extra +%.0f%%",
                         100*f.centreWeight,100*f.allSpeedBoost,100*f.lowSpeedBoost),
            "FFB \(f.state) · \(f.diagnosticSummary)\n"+f.message,
            f.transportSummary,
            "\nSound · \(soundEnabled ? "on" : "off") · volume \(Int(soundVolume*100))%",
            lastAudioMeter?.summary ?? "No playback stream observed",
            "\nRecent driving · steer, accelerator, brake and force in percent",
            driveDiagnostics.lines.isEmpty ? "No driving samples yet" : driveDiagnostics.lines.joined(separator:"\n"),
            "\nRecent events",history.lines().joined(separator:"\n")
        ]
        return lines.joined(separator:"\n")
    }

    @MainActor @discardableResult
    func copyDiagnostics(to pasteboard: NSPasteboard = .general) -> Bool {
        let text = diagnosticReport()
        pasteboard.clearContents()
        return pasteboard.setString(text,forType:.string)
    }
}

struct CopyDiagnosticsButton: View {
    let session: Session
    @State private var result: Bool?
    var body: some View {
        Button {
            result = session.copyDiagnostics()
        } label: {
            Label(result == true ? "Diagnostics copied" : result == false ? "Retry copy" : "Copy diagnostics",
                  systemImage:result == true ? "checkmark" : "doc.on.doc")
        }.help("Copy recent driving, wheel, audio and performance details to paste into a bug report.")
    }
}
