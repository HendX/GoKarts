import XCTest
import RacingCore
@testable import Apex

final class CornerRunTests: XCTestCase {
    func testRollingStartsAndPedalControl() {
        for venue in Venue.allCases {
            let lap = Lap(Circuit(venue),.electric)
            for turn in lap.track.corners {
                var run = CornerRun(lap,turn,mode:.pedals)
                var drive = run.rollingStart()
                XCTAssertGreaterThan(drive.pose.speed,0)
                XCTAssertEqual(drive.pose.point,lap.pose(at:run.start).point)
                XCTAssertGreaterThan(run.apex,0)
                XCTAssertLessThan(run.apex,run.length)
                for _ in 0..<1800 {
                    let ref = lap.pose(at:drive.pose.station)
                    let input = run.controls(ref.input,for:drive)
                    XCTAssertEqual(input.gas,ref.input.gas)
                    XCTAssertEqual(input.brake,ref.input.brake)
                    drive.advance(1/120,input,digital:false)
                    run.record(drive,dt:1/120)
                    if run.ended { break }
                }
                XCTAssertTrue(run.benchmarkClean)
                XCTAssertEqual(run.time,run.benchmarkTime,accuracy:0.002)
                XCTAssertEqual(run.stars,3)
                XCTAssertTrue(run.completed)
                XCTAssertEqual(run.length,run.progress)
                if venue == .hindmarsh && turn.number == 1 {
                    XCTAssertTrue(run.clean)
                    XCTAssertNil(run.brakeAt)
                    XCTAssertEqual(run.stars,3)
                }
            }
        }
    }
}

extension CornerRunTests {
    func testKeyboardPedalTimingCanClearP1AndNeverAppliesUnrequestedPedal() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        for turn in lap.track.corners {
            var run = CornerRun(lap,turn,mode:.pedals)
            var drive = run.rollingStart()
            while !run.ended {
                let cue = run.pedalTarget(for:drive)
                let input = Controls(gas:cue.gas > 0.08 ? 1 : 0,brake:cue.brake > 0.03 ? 1 : 0)
                let effective = run.controls(input,for:drive,keyboard:true)
                XCTAssertLessThanOrEqual(effective.gas,input.gas)
                XCTAssertLessThanOrEqual(effective.brake,input.brake)
                drive.advance(1/120,effective,digital:false)
                run.record(drive,dt:1/120)
            }
            XCTAssertTrue(run.clean,turn.code)
            XCTAssertEqual(run.stars,3,turn.code)
        }
    }
    func testRecordsRetryAndModeIsolation() throws {
        let domain = "ApexTests-"+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:domain))
        defer { storage.removePersistentDomain(forName:domain) }
        let s = Session(learn:true,storage:storage)
        let turn = s.track.corners[0]
        s.startDrill(turn,mode:.pedals)
        XCTAssertNil(s.study)
        XCTAssertNil(s.scene.ghost)
        XCTAssertFalse(s.playing)
        let start = s.pose
        XCTAssertGreaterThan(start.station,250)
        s.playPause()
        for _ in 0..<600 where s.playing {
            let ref = s.course.lap.pose(at:s.pose.station)
            s.advanceDrive(1/60,ref.input,digital:false)
        }
        XCTAssertFalse(s.playing)
        XCTAssertTrue(try XCTUnwrap(s.drill).clean)
        XCTAssertNil(s.trial.best)
        XCTAssertEqual(s.drive.laps,0)
        let recovered = DrillBook(storage)
        XCTAssertEqual(recovered.total(s.course.lap,.pedals),3)
        XCTAssertEqual(recovered.total(s.course.lap,.manual),0)
        s.reset()
        XCTAssertEqual(s.pose.point,start.point)
        XCTAssertEqual(s.priorRecord.attempts,1)
        XCTAssertEqual(s.drill?.time,0)
        s.nextDrill(-1)
        XCTAssertEqual(s.corner.number,13)
        s.startDrill(turn,mode:.manual)
        let input = Controls(steering:0.4,gas:0.6)
        let output = try XCTUnwrap(s.drill).controls(input,for:s.drive,keyboard:true)
        XCTAssertEqual(input.steering,output.steering)
        XCTAssertEqual(input.gas,output.gas)
        s.endDrill()
        XCTAssertNil(s.drill)
        XCTAssertEqual(s.pose.speed,0)
        XCTAssertNotNil(s.scene.ghost)
    }
    func testLiveLeanAndRelease() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var drive = CornerRun(lap,lap.track.corners[0],mode:.manual).rollingStart()
        drive.leanInput = 0.25
        drive.advance(0.5,Controls(),digital:true)
        XCTAssertEqual(drive.motion.torsoShift,0.25,accuracy:0.01)
        drive.leanInput = 0
        drive.advance(0.4,Controls(),digital:true)
        XCTAssertEqual(drive.motion.torsoShift,0,accuracy:0.01)
    }
    func testReleaseGradesAndStreak() {
        var attempt = LeanAttempt()
        func input(_ cue: LeanTiming.Cue, _ amount: Float, _ frames: Int) {
            for _ in 0..<frames {
                attempt.sample(cue:cue,number:1,sign:1,demand:amount,dt:0.01)
            }
        }
        input(.shift,0.25,40); input(.release,0,25)
        XCTAssertEqual(attempt.streak,1)
        input(.shift,0.1,30); input(.release,0,22)
        XCTAssertEqual(attempt.streak,2)
        input(.shift,0.25,30); input(.release,0.25,25)
        XCTAssertEqual(attempt.streak,0)
        XCTAssertTrue(attempt.result.contains("too long"))
        input(.shift,0.25,15); input(.shift,0,25); input(.release,0,25)
        XCTAssertTrue(attempt.result.contains("early"))
    }
}

extension CornerRunTests {
    func testFirstLeftCoachesLiftTimingAndTimeout() throws {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var run = CornerRun(lap,lap.track.corners[0],mode:.pedals)
        XCTAssertGreaterThan(try XCTUnwrap(run.referenceLift),2)
        var drive = run.rollingStart()
        while !run.ended {
            let input = Controls(gas:run.progress > run.apex ? 1 : 0)
            drive.advance(1/120,run.controls(input,for:drive),digital:false)
            run.record(drive,dt:1/120)
        }
        XCTAssertTrue(run.completed)
        XCTAssertTrue(run.feedback.contains("early"),run.feedback)
        var stalled = CornerRun(lap,lap.track.corners[0],mode:.manual)
        drive = stalled.rollingStart()
        while !stalled.ended {
            drive.advance(1/60,Controls(brake:1),digital:true)
            stalled.record(drive,dt:1/60)
        }
        XCTAssertFalse(stalled.completed)
        XCTAssertEqual(stalled.stars,0)
        XCTAssertTrue(stalled.feedback.contains("timed out"))
    }
}
