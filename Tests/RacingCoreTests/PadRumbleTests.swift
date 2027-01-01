import CoreHaptics
import XCTest
import GameController
@testable import Apex
@testable import RacingCore

private final class TestPulse: NSObject, CHHapticPatternPlayer {
    var isMuted = false
    var pending = false
    var active = false
    var failCancel = false
    var stoppedWhileMuted = false
    func start(atTime time: TimeInterval) throws {
        pending = time > CHHapticTimeImmediate
        active = !pending
    }
    func stop(atTime time: TimeInterval) throws { stoppedWhileMuted = isMuted; active = false }
    func cancel() throws {
        if failCancel { throw NSError(domain:"TestPulse",code:1) }
        pending = false
        active = false
    }
    func sendParameters(_ parameters: [CHHapticDynamicParameter],atTime time: TimeInterval) throws {}
    func scheduleParameterCurve(_ parameterCurve: CHHapticParameterCurve,atTime time: TimeInterval) throws {}
}

final class PadRumbleTests: XCTestCase {
    func testCancelStopsCurrentAndQueuedRoadAndKerbPulses() throws {
        let road = TestPulse(), queued = TestPulse(), kerb = TestPulse(), interrupted = TestPulse()
        try queued.start(atTime:0.04)
        for pulse in [road,kerb,interrupted] { try pulse.start(atTime:CHHapticTimeImmediate) }
        interrupted.failCancel = true
        var textures: [CHHapticPatternPlayer] = [road,queued]
        var taps: [Int:CHHapticPatternPlayer] = [1:kerb,2:interrupted]
        PadRumble.cancelPlayers(textures:&textures,taps:&taps)
        XCTAssertFalse(queued.pending)
        XCTAssertFalse(road.active || kerb.active || interrupted.active)
        XCTAssertTrue([road,queued,kerb,interrupted].allSatisfy { $0.isMuted && $0.stoppedWhileMuted })
        XCTAssertTrue(textures.isEmpty && taps.isEmpty)
    }

    func testMovingTimeTrialCannotRestartRumbleAfterExit() {
        let session = Session.mainMenu(storage:nil,features:.shipping)
        session.chooseMode(.trial)
        session.enterGarage()
        session.chooseInput(.gamepad,persist:false)
        session.startEvent()
        session.drive = Drive(session.course.lap,start:session.drive.pose,speed:8)
        XCTAssertNotNil(session.padRumbleDrives.first)
        session.pauseMenu()
        XCTAssertNil(session.padRumbleDrives.first)
        session.resumeEvent()
        XCTAssertNotNil(session.padRumbleDrives.first)
        session.pauseMenu()
        session.leaveEvent()
        XCTAssertEqual(session.menu.last,.home)
        XCTAssertNil(session.padRumbleDrives.first)
        XCTAssertNil(session.padRumbleDrives.second)
    }

    func testRaceSilencesMovingKartOnPauseAndFinish() throws {
        let session = Session.mainMenu(storage:nil,features:.shipping)
        session.chooseMode(.race)
        session.enterGarage()
        session.chooseInput(.gamepad,persist:false)
        session.startEvent()
        session.raceEvent?.countdown = 0
        session.drive = Drive(session.course.lap,start:session.drive.pose,speed:8)
        XCTAssertNotNil(session.padRumbleDrives.first)
        session.pauseMenu()
        XCTAssertNil(session.padRumbleDrives.first)
        session.resumeEvent()
        XCTAssertNotNil(session.padRumbleDrives.first)
        session.raceEvent?.playerFinish = 60
        session.advanceDrive(1/60,Controls(),digital:false)
        XCTAssertEqual(session.menu.last,.finish)
        XCTAssertNil(session.padRumbleDrives.first)
    }

    func testPulseCadenceAndStrengthFollowSpeedAndTyreContact() throws {
        func pulses(speed: Float, hz: Int) -> Int {
            var train = KerbPulseTrain()
            return (0..<hz).compactMap { _ in train.next(contact:1,speed:speed,dt:1/Float(hz)) }.count
        }
        for hz in [30,60,120] {
            XCTAssertEqual(pulses(speed:Circuit.rippleSpacing*5,hz:hz),5)
            XCTAssertEqual(pulses(speed:Circuit.rippleSpacing*15,hz:hz),15)
            XCTAssertEqual(pulses(speed:42,hz:hz),20)
        }
        var train = KerbPulseTrain()
        XCTAssertNil(train.next(contact:1,speed:0,dt:0.02))
        let slow = try XCTUnwrap(train.next(contact:1,speed:3,dt:0.02))
        XCTAssertNil(train.next(contact:0,speed:15,dt:0.02))
        let graze = try XCTUnwrap(train.next(contact:0.25,speed:15,dt:0.02))
        XCTAssertNil(train.next(contact:0,speed:15,dt:0.02))
        let fast = try XCTUnwrap(train.next(contact:1,speed:15,dt:0.02))
        XCTAssertGreaterThan(fast,slow)
        XCTAssertGreaterThan(fast,graze)
    }

    func testMonartoKerbDrivesOnlyThePadOfTheKartOnTheStrip() throws {
        let session = Session.mainMenu(storage:nil)
        session.chooseMode(.duel)
        session.padCount = 2
        session.pickTrack(.layout(.monartoA))
        session.enterGarage()
        session.startEvent()
        XCTAssertNil(session.padRumbleDrives.first)
        XCTAssertNil(session.padRumbleDrives.second)
        session.raceEvent?.countdown = 0

        let lap = session.course.lap, track = lap.track
        let turn = track.corners[0], section = track.section(turn.apex)
        func drive(offset: Float) -> Drive {
            var pose = lap.pose(at:turn.apex)
            pose.point = section.across(offset)
            pose.forward = section.forward
            var drive = Drive(lap,start:pose,speed:8)
            drive.advance(0.06,Controls(),digital:false)
            return drive
        }
        session.drive = drive(offset:0)
        session.second?.drive = drive(offset:turn.sign*(track.width(at:turn.apex)/2+0.25-0.68))
        let onRoad = try XCTUnwrap(session.padRumbleDrives.first)
        let onKerb = try XCTUnwrap(session.padRumbleDrives.second)
        var first = KerbPulseTrain(), second = KerbPulseTrain()
        XCTAssertNil(first.next(contact:onRoad.kerb,speed:onRoad.pose.speed,dt:1/60))
        XCTAssertNotNil(second.next(contact:onKerb.kerb,speed:onKerb.pose.speed,dt:1/60))

        session.raceEvent?.playerFinish = 60
        XCTAssertNil(session.padRumbleDrives.first)
        XCTAssertNotNil(session.padRumbleDrives.second)
        session.pauseMenu()
        XCTAssertNil(session.padRumbleDrives.second)
        session.resumeEvent()
        session.rumbleStrength = .off
        XCTAssertNil(session.padRumbleDrives.second)
    }

    func testRumblePreferenceSurvivesRelaunch() throws {
        let suite = "PadRumbleTests."+UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        let session = Session.mainMenu(storage:store)
        XCTAssertEqual(session.rumbleStrength,.normal)
        session.rumbleStrength = .strong
        XCTAssertEqual(Session.mainMenu(storage:store).rumbleStrength,.strong)
        session.rumbleStrength = .off
        XCTAssertEqual(Session.mainMenu(storage:store).rumbleStrength,.off)
    }
}

extension PadRumbleTests {
    func testBrakingLockupAndScrubHaveDistinctEnvelopes() {
        func peaks(_ grip: GripRumble) -> Int {
            let values = (0...240).map { grip.vibration(metres:0,seconds:Double($0)/240) }
            return (1..<240).filter { values[$0-1] < values[$0] && values[$0] >= values[$0+1] }.count
        }
        var feel = GripRumble(road:0,braking:0.2,sliding:0,locked:0,kerb:0)
        XCTAssertEqual(peaks(feel),0)
        feel.locked = 0.25
        XCTAssertEqual(peaks(feel),9)
        feel.locked = 0
        feel.sliding = 0.25
        XCTAssertEqual(peaks(feel),19)
    }

    private func straight(_ lap: Lap, at station: Float, offset: Float = 0,
                          heading: Float = 1, speed: Float = 12) -> Drive {
        let road = lap.track.section(station)
        var p = lap.pose(at:station)
        p.point = road.across(offset)
        p.forward = road.forward*heading
        return Drive(lap,start:p,speed:speed)
    }

    func testLeftAndRightKerbsFollowTheKartAndFoldIntoOneMotorWhenNeeded() {
        XCTAssertEqual(PadRumble.localities([.default,.handles,.leftHandle,.rightHandle]),[.leftHandle,.rightHandle])
        XCTAssertEqual(PadRumble.localities([.default,.handles,.leftHandle]),[.handles])
        XCTAssertEqual(PadRumble.localities([.default]),[.default])
        XCTAssertEqual(PadRumble.localities([.default,.handles,.leftHandle,.rightHandle],sharedOnly:true),[.handles])
        let lap = Lap(Circuit(.outdoor),.four)
        for heading: Float in [-1,1] {
            for edge: Float in [-1,1] {
                var d = straight(lap,at:10,offset:edge*(lap.track.kerbStart+0.28-0.68),heading:heading)
                d.advance(0.09,Controls(),digital:false)
                let feel = DrivingRumble(d)
                let left = feel.grip(.leftHandle), right = feel.grip(.rightHandle)
                let onLeft = heading*edge > 0
                XCTAssertGreaterThan(onLeft ? left.kerb : right.kerb,0.85)
                XCTAssertEqual(onLeft ? right.kerb : left.kerb,0)
                XCTAssertEqual(feel.grip(.default).kerb,max(left.kerb,right.kerb))
                XCTAssertGreaterThan(min(left.road,right.road),0)
            }
        }
    }

    func testRollingTextureChangesWithSurfaceSpeedAndTheWheelsOnTheVerge() {
        let lap = Lap(Circuit(.outdoor),.four)
        let stopped = DrivingRumble(straight(lap,at:8,speed:0))
        let slow = DrivingRumble(straight(lap,at:8,speed:2))
        let road = DrivingRumble(straight(lap,at:8))
        let hall = DrivingRumble(straight(Lap(Circuit(.hindmarsh),.electric),at:8))
        XCTAssertEqual(stopped.grip(.default).vibration(metres:8,seconds:1),0)
        XCTAssertGreaterThan(road.road.x,slow.road.x)
        XCTAssertGreaterThan(road.road.x,hall.road.x)
        XCTAssertEqual(road.road.x,road.road.y)
        XCTAssertEqual(road.braking,.zero)
        XCTAssertEqual(road.sliding,.zero)
        var straddling = straight(lap,at:8,offset:lap.track.kerbStart+lap.track.kerbWidth+0.4-0.68)
        straddling.advance(0.1,Controls(),digital:false)
        let verge = DrivingRumble(straddling)
        XCTAssertGreaterThan(verge.loose.x,verge.loose.y*1.5)
    }

    func testStraightBrakingBuildsEvenPressureAndLockupHasItsOwnSignal() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let d = straight(lap,at:lap.track.length-14,speed:12.5)
        var braking = d
        braking.advance(0.2,Controls(brake:0.45),digital:false)
        let grip = DrivingRumble(braking)
        XCTAssertGreaterThan(grip.braking.x,0.02)
        XCTAssertEqual(grip.braking.x,grip.braking.y,accuracy:0.0001)
        XCTAssertEqual(grip.locked,.zero)
        XCTAssertEqual(grip.sliding,.zero)
        var lockup = d
        lockup.advance(0.7,Controls(brake:1),digital:false)
        XCTAssertGreaterThan(DrivingRumble(lockup).locked.x,0.25)
        lockup.advance(0.2,Controls(),digital:false)
        XCTAssertEqual(DrivingRumble(lockup).locked,.zero)
    }

    func testLateralScrubFollowsTheLoadedSideInMirroredTurns() {
        let lap = Lap(Circuit(.outdoor),.two)
        for steering: Float in [-0.52,0.52] {
            var d = straight(lap,at:10,speed:18)
            d.advance(0.22,Controls(steering:steering),digital:false)
            let feel = DrivingRumble(d)
            let outer = steering > 0 ? feel.sliding.x : feel.sliding.y
            let inner = steering > 0 ? feel.sliding.y : feel.sliding.x
            XCTAssertGreaterThan(outer,0.18)
            XCTAssertGreaterThan(outer,inner+0.04)
            XCTAssertEqual(feel.braking,.zero)
            XCTAssertEqual(feel.locked,.zero)
        }
    }
}
