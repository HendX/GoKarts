import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class PracticeTests: XCTestCase {
    func testPracticeControlsOnlyTheRider() throws {
        let s = Session(learn:true)
        s.startPractice()
        let practice = try XCTUnwrap(s.practice)
        XCTAssertTrue(s.playing)
        XCTAssertFalse(s.driving)
        XCTAssertNil(s.study)
        s.clock = s.course.lap.time(at:s.track.corners[0].apex)
        let reference = s.scene
        practice.advance(1,1)
        let shifted = s.scene
        XCTAssertEqual(reference.pose.point,shifted.pose.point)
        XCTAssertEqual(reference.pose.speed,shifted.pose.speed)
        XCTAssertEqual(reference.motion.roadAngle,shifted.motion.roadAngle)
        XCTAssertGreaterThan(shifted.rider.head.x,reference.rider.head.x+0.05)
        let right = LeanReading(shifted.motion,s.vehicle)
        XCTAssertTrue(right.leftTurn)
        XCTAssertLessThan(right.inside,right.baseline)
        practice.advance(1,-1)
        let left = LeanReading(s.scene.motion,s.vehicle)
        XCTAssertGreaterThan(left.inside,left.baseline)
        XCTAssertEqual(left.baseline,right.baseline)
        let t = s.clock
        s.advance(0.2)
        XCTAssertEqual(s.clock,t+0.1,accuracy:0.001)
        s.pause()
        let frozen = practice.shift
        s.advance(0.2)
        XCTAssertEqual(frozen,practice.shift)
        s.playPause()
        s.advance(1)
        XCTAssertEqual(practice.shift,0,accuracy:0.001)
        s.freezeApex()
        XCTAssertFalse(s.playing)
        XCTAssertEqual(s.pose.station,s.course.apex(s.corner),accuracy:0.001)
        let frozenPoint = s.pose.point
        XCTAssertTrue(practice.adjustAmount(key:21)) // Full lean preset
        practice.pointer = 1
        s.advance(0.5)
        XCTAssertGreaterThan(practice.shift,0.9)
        practice.pointer = -1
        s.advance(0.5)
        XCTAssertLessThan(practice.shift,-0.9)
        XCTAssertEqual(frozenPoint,s.pose.point)
        practice.pointer = 0
        s.advance(1)
        XCTAssertEqual(practice.shift,0)
        s.loop()
        XCTAssertNotNil(s.repeatCorner)
        s.setMode(true)
        XCTAssertNil(s.practice)
        XCTAssertNil(s.repeatCorner)
        XCTAssertEqual(s.pose.speed,0)
        XCTAssertEqual(s.scene.motion.torsoShift,0)
    }

    func testRightTurnAndModeTransitions() throws {
        let s = Session()
        s.select(vehicle:.formula)
        s.startPractice()
        XCTAssertNotEqual(s.vehicle,.formula)
        s.jump(s.track.corners[6])
        let practice = try XCTUnwrap(s.practice)
        var m = Motion()
        m.lateral = -6
        m.torsoShift = -0.9
        let reading = LeanReading(m,s.vehicle)
        XCTAssertFalse(reading.leftTurn)
        XCTAssertLessThan(reading.inside,reading.baseline)
        practice.pointer = 1
        s.advance(0.2)
        XCTAssertEqual(practice.shift,0.25,accuracy:0.05)
        s.reset()
        XCTAssertEqual(practice.shift,0)
        s.startLesson(.body)
        XCTAssertNil(s.practice)
        XCTAssertNotNil(s.study)
        s.startPractice()
        s.setMode(false)
        XCTAssertNil(s.practice)
        XCTAssertFalse(s.playing)
    }

    func testGripBudgetIsConsistent() {
        for vehicle in Vehicle.allCases {
            for i in 0...100 {
                let turn = Float(i)/100
                let brake = vehicle.brakeBudget(turning:turn)
                XCTAssertEqual(vehicle.turnBudget(brake:brake,acceleration:0),turn,accuracy:0.0001)
            }
        }
        XCTAssertLessThan(Vehicle.electric.turnBudget(brake:0.5,acceleration:0),
                          Vehicle.formula.turnBudget(brake:0.5,acceleration:0))
    }

    func testGhostTimingIsInvertible() {
        for venue in Venue.allCases {
            let lap = Lap(Circuit(venue),.electric)
            let run = Ghost(target:lap,pace:0.74,standing:true)
            let pro = Ghost(target:lap,pace:0.93,standing:true)
            let flying = Ghost(target:lap,pace:0.74,standing:false)
            XCTAssertEqual(run.pose(at:0).speed,0)
            XCTAssertGreaterThan(run.duration,pro.duration)
            XCTAssertGreaterThan(run.duration,flying.duration)
            XCTAssertEqual(run.pose(at:run.duration).point,lap.samples[0].point)
            XCTAssertTrue(run.valid(for:lap))
            for i in 0...100 {
                let t = run.duration*Float(i)/100
                XCTAssertEqual(run.time(at:run.pose(at:t).station),t,accuracy:0.001)
            }
        }
    }

    func testWallContactFinishesWithoutAwardingBest() throws {
        let s = Session(learn:true)
        s.setMode(true)
        let lap = s.course.lap
        // Seed a glancing strike deliberately. This verifies invalidation
        // even as grip and the pace of a clean lap change between revisions.
        let road = lap.track.section(0)
        var exit = lap.pose(at:0)
        exit.point = road.across(lap.track.wallOffset-0.78)
        exit.forward = normalize(road.forward+left(road.forward)*0.25)
        s.drive = Drive(lap,start:exit,speed:7.7)
        s.trial = TimeTrial(s.drive)
        s.advanceDrive(0.15,Controls(),digital:false)
        XCTAssertTrue(s.drive.touchedWall)
        for _ in 0..<3500 {
            let p = s.pose
            let d = lap.pose(at:p.station+3.5).point-p.point
            let curve = 2*dot(d,left(p.forward))/max(1,length_squared(d))
            let steer = -atan(curve*lap.vehicle.wheelbase)/0.46
            s.advanceDrive(1/60,Controls(steering:steer,gas:p.speed < 7.7 ? 1 : 0),digital:false)
            if s.drive.laps == 1 { break }
        }
        XCTAssertEqual(s.drive.laps,1)
        XCTAssertNotNil(s.drive.lastTime)
        XCTAssertFalse(s.drive.lastWasClean)
        XCTAssertEqual(s.trial.lastColours,[.invalid,.purple,.purple])
        XCTAssertEqual(s.trial.lapColour,.invalid)
        XCTAssertNil(s.trial.records.sectorBests[0])
        XCTAssertNotNil(s.trial.records.sectorBests[1])
        XCTAssertNotNil(s.trial.records.sectorBests[2])
        XCTAssertFalse(s.drive.touchedWall)
        XCTAssertNil(s.trial.best)
        XCTAssertEqual(s.trial.previous.count,3)
        XCTAssertEqual(s.trial.opponent?.pose(at:0).speed ?? 0,lap.samples[0].speed*0.74,accuracy:0.001)
    }

    func testCleanRecordAndSectorTiming() throws {
        let domain = "ApexTests-"+UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName:domain))
        defer { defaults.removePersistentDomain(forName:domain) }
        let s = Session(learn:true,storage:defaults)
        s.setMode(true)
        let lap = s.course.lap
        for _ in 0..<4000 {
            let p = s.pose
            let d = lap.pose(at:p.station+2.4).point-p.point
            let curve = 2*dot(d,left(p.forward))/max(1,length_squared(d))
            let steer = -atan(curve*lap.vehicle.wheelbase)/0.46
            s.advanceDrive(1/60,Controls(steering:steer,gas:p.speed < 6 ? 1 : 0),digital:false)
            if s.drive.contact > 0 { XCTFail("Contact at \(s.pose.station)"); break }
            if s.drive.laps == 1 { break }
        }
        let time = try XCTUnwrap(s.drive.lastTime)
        XCTAssertTrue(s.drive.lastWasClean)
        XCTAssertLessThan(s.drive.elapsed,1/60)
        XCTAssertEqual(s.trial.previous.count,3)
        XCTAssertEqual(s.trial.previous.last,time)
        XCTAssertEqual(time,s.trial.best?.duration)
        s.reset()
        XCTAssertEqual(s.trial.best?.duration,time)
        s.trial.choose(.personal)
        XCTAssertEqual(s.trial.opponent?.duration,time)
        s.trial.choose(.solo)
        XCTAssertNil(s.trial.ghost(0))
        s.select(vehicle:.four)
        XCTAssertNil(s.trial.best)
        s.select(vehicle:.electric)
        XCTAssertEqual(s.trial.best?.duration,time)
    }
}

extension PracticeTests {
    func testLeanExampleShowsCostAndBenefitAtOnePoint() throws {
        let s = Session(learn:true)
        s.startPractice()
        let practice = try XCTUnwrap(s.practice)
        for number in [1,4] {
            s.jump(s.track.corners[number-1])
            s.showLeanExample()
            let original = s.pose
            XCTAssertFalse(s.playing)
            func reading() -> LeanReading { LeanReading(s.scene.motion,s.vehicle) }
            XCTAssertEqual(reading().effect,0)
            for _ in 0..<16 { s.advance(0.1) }
            let inward = reading()
            XCTAssertEqual(inward.leftTurn,number == 1)
            XCTAssertEqual(inward.effect,-1)
            XCTAssertLessThan(inward.turnChange,0)
            XCTAssertLessThan(inward.lessDrag,0)
            XCTAssertGreaterThan(inward.inside,inward.baseline)
            for _ in 0..<22 { s.advance(0.1) }
            let outward = reading()
            XCTAssertEqual(outward.effect,1)
            XCTAssertGreaterThan(outward.turnChange,0)
            XCTAssertGreaterThan(outward.lessDrag,0)
            XCTAssertLessThan(outward.inside,outward.baseline)
            XCTAssertEqual(outward.axle.drag,s.scene.motion.axleEffect(s.vehicle).drag)
            XCTAssertEqual(original.point,s.pose.point)
            XCTAssertEqual(original.speed,s.pose.speed)
            for _ in 0..<18 { s.advance(0.1) }
            XCTAssertNil(practice.exampleTime)
            XCTAssertEqual(reading().effect,0)
        }
        s.showLeanExample()
        practice.pointer = 1
        s.advance(0.2)
        XCTAssertNil(practice.exampleTime)
        XCTAssertEqual(practice.shift,0.25,accuracy:0.05)
    }

    func testNoInventedGainsOnStraightOrUnloadedTyre() {
        var m = Motion()
        m.torsoShift = 1
        let straight = LeanReading(m,.electric)
        XCTAssertEqual(straight.effect,0)
        XCTAssertEqual(straight.turnChange,0)
        XCTAssertEqual(straight.lessDrag,0)
        m.lateral = 12
        m.roadAngle = -0.3
        let unloaded = LeanReading(m,.two)
        XCTAssertEqual(unloaded.inside,0)
        XCTAssertEqual(unloaded.baseline,0)
        XCTAssertEqual(unloaded.effect,0)
        XCTAssertEqual(unloaded.turnChange,0)
        XCTAssertEqual(m.axleEffect(.formula).drag,0)
        XCTAssertEqual(m.axleEffect(.formula).turnFactor,1)
    }
}

extension PracticeTests {
    func testTyreHighlightsTrackChangesFromNeutralRatherThanTotalLoad() throws {
        let s = Session(learn:true)
        s.startPractice()
        let practice = try XCTUnwrap(s.practice)
        for turn in [1,4] {
            s.jump(s.track.corners[turn-1])
            s.freezeApex()
            let reference = try XCTUnwrap(s.scene.lean)
            XCTAssertTrue(reference.tyre(left:true).neutral)
            XCTAssertTrue(reference.tyre(left:false).neutral)
            for direction: Float in [-1,1] {
                practice.advance(1,direction)
                let r = try XCTUnwrap(s.scene.lean)
                let a = r.tyre(left:true), b = r.tyre(left:false)
                XCTAssertLessThan(a.change*direction,0)
                XCTAssertGreaterThan(b.change*direction,0)
                XCTAssertEqual(a.change,-b.change,accuracy:0.00001)
                XCTAssertEqual(a.baseline,1-reference.rear,accuracy:0.00001)
                XCTAssertEqual(b.baseline,reference.rear,accuracy:0.00001)
                XCTAssertGreaterThan(a.strength,0.5)
                XCTAssertLessThanOrEqual(a.strength,1)
                for camera in [Camera.chase,.balance] {
                    practice.camera = camera
                    let labels = TyreCallouts(scene:s.scene,reading:r)
                    let size = CGSize(width:668,height:560)
                    let l = labels.anchor(left:true,size:size), right = labels.anchor(left:false,size:size)
                    XCTAssertLessThan(l.x+115,right.x)
                    for point in [l,right] {
                        XCTAssertTrue(CGRect(origin:.zero,size:size).contains(point))
                    }
                }
            }
        }
        s.setMode(true)
        XCTAssertNil(s.scene.lean)
    }
}

extension PracticeTests {
    func testAdjustableKeysAndSmoothRelease() {
        let p = LeanPractice()
        func hold(_ keys: Set<UInt16>, _ frames: Int) {
            for _ in 0..<frames {
                p.update(1/60,demand:p.demand(keys:keys,stick:0),playing:true)
            }
        }
        hold([2],180)
        XCTAssertEqual(p.shift,0.25,accuracy:0.001)
        XCTAssertTrue(p.adjustAmount(key:125))
        hold([2],60)
        XCTAssertEqual(p.shift,0.20,accuracy:0.001)
        XCTAssertTrue(p.adjustAmount(key:13))
        for key in UInt16(18)...21 {
            XCTAssertTrue(p.adjustAmount(key:key))
            hold([123],60)
            XCTAssertEqual(p.shift,-Float(key-17)/4,accuracy:0.001)
        }
        hold([],12)
        XCTAssertLessThan(abs(p.shift),0.07)
        hold([],30)
        XCTAssertEqual(p.shift,0)
        for _ in 0..<30 { _ = p.adjustAmount(key:1) }
        XCTAssertEqual(p.amount,5)
        hold([0],60)
        XCTAssertEqual(p.shift,-0.05,accuracy:0.001)
        hold([0,2],60)
        XCTAssertEqual(p.shift,0)
        XCTAssertEqual(p.demand(keys:[],stick:0.68),0.68)
        XCTAssertEqual(p.demand(keys:[124],stick:-0.75),0.05)
        for _ in 0..<30 { _ = p.adjustAmount(key:126) }
        XCTAssertEqual(p.amount,100)
        XCTAssertFalse(p.adjustAmount(key:2))
    }

    func testCueStopsAtApexEvenUnderSustainedLoad() throws {
        let s = Session(learn:true)
        s.startPractice()
        let lap = s.course.lap
        for number in [1,2,3,4,6,7,13] {
            let turn = s.track.corners[number-1]
            let t = lap.time(at:s.course.apex(turn))
            s.clock = t-0.1
            let approaching = try XCTUnwrap(s.scene.lean)
            XCTAssertEqual(approaching.cue,.shift,turn.code)
            XCTAssertEqual(approaching.leftTurn,turn.sign > 0)
            s.clock = t
            XCTAssertEqual(s.scene.lean?.cue,.release,turn.code)
            s.clock = t+0.22
            XCTAssertEqual(s.scene.lean?.cue,.release,turn.code)
        }
        let t = lap.time(at:s.course.apex(s.track.corners[0]))
        s.clock = t+0.65
        XCTAssertTrue(try XCTUnwrap(s.scene.lean).cornering)
        XCTAssertEqual(s.scene.lean?.cue,.centre)
        s.freezeApex()
        XCTAssertEqual(s.scene.lean?.cue,.explore)
        s.playPause()
        XCTAssertEqual(s.scene.lean?.cue,.release)
    }

    func testShortCueWindowsAcrossTracks() {
        for venue in Venue.allCases {
            for kart in [Vehicle.four,.electric,.two] {
                let lap = Lap(Circuit(venue),kart)
                let apexes = lap.track.corners.map { $0.apex+CornerStudy(lap,$0).apexOffset }
                let timing = LeanTiming(lap:lap,apexes:apexes)
                for (index,window) in timing.windows.enumerated() {
                    XCTAssertLessThanOrEqual(window.lead,0.601)
                    for offset: Float in [0,0.05,0.25,0.7] {
                        let cue = timing.cue(at:window.apex+offset,lateral:8*window.sign,insideLoad:0.25,repeating:index+1)
                        XCTAssertNotEqual(cue,.shift)
                    }
                    for lateral: Float in [0,-8*window.sign] {
                        XCTAssertNotEqual(timing.cue(at:window.apex-0.05,lateral:lateral,insideLoad:0.25,repeating:nil),.shift)
                    }
                    XCTAssertNotEqual(timing.cue(at:window.apex-0.05,lateral:8*window.sign,insideLoad:0,repeating:nil),.shift)
                }
            }
        }
    }
}
