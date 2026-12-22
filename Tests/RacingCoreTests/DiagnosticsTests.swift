import AudioToolbox
import QuartzCore
import XCTest
import RacingCore
@testable import Apex

final class DiagnosticsTests: XCTestCase {
    func testDefaultOutputCallbackFeedsStereoAndReportsRejectedBuffers() {
        let meter = AudioPlaybackMeter()
        meter.select(route:"HDMI · device 48000 Hz")
        meter.select(path:"System output unit")
        let output = DefaultAudioOutput(render:{ samples,count in
            for i in 0..<count {
                samples[2*i] = 0.125
                samples[2*i+1] = -0.25
            }
            return SIMD2(0.125,0.25)
        },meter:meter)
        var values = [Float](repeating:0,count:7)
        values.withUnsafeMutableBytes { bytes in
            let buffer = AudioBuffer(mNumberChannels:2,mDataByteSize:24,mData:bytes.baseAddress)
            var list = AudioBufferList(mNumberBuffers:1,mBuffers:buffer)
            XCTAssertEqual(output.fill(&list,frames:3),noErr)
            XCTAssertEqual(output.fill(&list,frames:4),kAudio_ParamError)
        }
        XCTAssertEqual(values,[0.125,-0.25,0.125,-0.25,0.125,-0.25,0])
        XCTAssertTrue(meter.summary.contains("12.5% / 25.0%"))
        XCTAssertTrue(meter.summary.contains("rejected 1"))
        XCTAssertTrue(meter.summary.contains("HDMI"))
        meter.select(path:"Audio Queue")
        XCTAssertTrue(meter.summary.contains("last signal never"))
        XCTAssertTrue(meter.summary.contains("HDMI"))
        meter.reset()
        XCTAssertFalse(meter.summary.contains("HDMI"))
    }

    func testHistoryKeepsRecentEventsAndDrivingSamplesBounded() {
        let history = DiagnosticHistory()
        for i in 0..<48 { history.record("event \(i)") }
        XCTAssertEqual(history.lines().count,40)
        XCTAssertTrue(history.lines().first!.hasSuffix("event 8"))
        XCTAssertTrue(history.lines().last!.hasSuffix("event 47"))
        let drive = DriveDiagnostics()
        for i in 0..<40 { drive.frame(at:Double(i)/2,interval:0.5) { "frame \(i)" } }
        XCTAssertEqual(drive.lines.count,12)
        XCTAssertTrue(drive.lines.first!.hasSuffix("frame 28"))
    }

    @MainActor func testReportKeepsDrivingSamplesWhenPausedAndOmitsPersonalFields() {
        let session = Session.mainMenu(storage:nil)
        session.chooseMode(.practice)
        session.enterGarage()
        session.startEvent()
        for _ in 0..<120 { session.advanceDrive(1/60,Controls(gas:1),digital:false) }
        let start = CACurrentMediaTime()
        for i in 1...90 { session.tick(start+Double(i)/60,pollPad:false) }
        let samples = session.driveDiagnostics.lines
        XCTAssertTrue(samples.contains { $0.contains("km/h") && !$0.contains("+0 km/h") })
        session.pauseMenu()
        for i in 91...150 { session.tick(start+Double(i)/60,pollPad:false) }
        XCTAssertEqual(session.driveDiagnostics.lines,samples)
        let marker = "private-fixture-239"
        session.roomHostKey = marker
        session.deviceLabel = marker
        session.soundError = marker
        session.online.status = marker
        let report = session.diagnosticReport()
        XCTAssertFalse(report.contains(marker))
        for value in ["menu pause","Steer right","Throttle","Brake","FFB","Sound","km/h","Recent events"] {
            XCTAssertTrue(report.contains(value),value)
        }
    }
}
