import XCTest
@testable import Apex
@testable import RacingCore

final class KartAssistsTests: XCTestCase {
    func testTrialPreferencesAndBroadcast() throws {
        let name = "test.trial."+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { storage.removePersistentDomain(forName:name) }
        storage.set(true,forKey:"apex.autoLean")
        let s = Session.mainMenu(storage:storage,features:.shipping)
        XCTAssertEqual(s.autoLean,.full)
        s.autoLean = .half
        s.chooseMode(.trial)
        s.trialTraffic = .busy
        s.nightLighting = true
        s.chooseMode(.race)
        s.nightLighting = false
        let restored = Session.mainMenu(storage:storage,features:.shipping)
        restored.chooseMode(.trial)
        XCTAssertEqual(restored.autoLean,.half)
        XCTAssertEqual(restored.trialTraffic,.busy)
        XCTAssertTrue(restored.nightLighting)
        var scene = restored.scene
        scene.nightLighting = restored.nightLighting
        for traffic in TrialTraffic.allCases {
            let shot = HomeRace.replay(scene,seconds:0,traffic:traffic)
            XCTAssertEqual(shot.racers.count,traffic.opponents)
            XCTAssertTrue(shot.nightLighting)
            XCTAssertNotEqual(shot.pose.point,HomeRace.replay(scene,seconds:1,traffic:traffic).pose.point)
            for t in stride(from:0.0,to:42,by:0.5) {
                let frame = HomeRace.replay(scene,seconds:t,traffic:traffic).frame(1.8)
                XCTAssertTrue(frame.ahead.x.isFinite && frame.right.y.isFinite)
            }
        }
    }

    func testControllerMapsAffectAccelerationAndLapPlanner() {
        var track = Circuit(.hindmarsh)
        let sprintLaunch = track.power(.two,at:8)
        var launches = [Float](), planned = [Float]()
        for power in ElectricPower.allCases {
            track.electricPower = power
            let lap = Lap(track,.electric)
            var car = Drive(lap)
            car.advance(1.5,Controls(gas:1),digital:false)
            launches.append(car.pose.speed)
            planned.append(lap.duration)
            XCTAssertLessThanOrEqual(lap.samples.map(\.speed).max() ?? .infinity,track.speedLimit(.electric)+0.01)
            XCTAssertEqual(track.power(.two,at:8),sprintLaunch)
            XCTAssertEqual(track.speedLimit(.four),Vehicle.four.topSpeed)
        }
        XCTAssertLessThan(launches[0],launches[1])
        XCTAssertLessThan(launches[1],launches[2])
        XCTAssertGreaterThan(planned[0],planned[1])
        XCTAssertGreaterThan(planned[1],planned[2])
    }

    func testSavedComboAndPowerMapSurviveReturningToTheGarage() throws {
        let name = "apex.assists.test."+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { storage.removePersistentDomain(forName:name) }
        let rows = LapRecords(fastest:[TimedLap(time:28,sectors:[9,10,9])],sectorBests:[9,10,9])
        storage.set(try PropertyListEncoder().encode(rows),forKey:"apex.trial.v2.P1 Hindmarsh.layout4.Electric.times")
        let s = Session.mainMenu(storage:storage)
        s.chooseMode(.trial); s.enterGarage(); s.startEvent()
        XCTAssertEqual(s.trial.records.fastest.first?.time,28)
        s.pauseMenu(); s.performEventAction(.assists)
        XCTAssertEqual(s.menu.last,.assists)
        s.guide = false; s.automaticLean = true
        s.applyElectricPower(.training)
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertEqual(s.drive.lap.track.electricPower,.training)
        XCTAssertNil(s.trial.records.fastest.first)
        XCTAssertEqual(s.drive.elapsed,0)
        let reopened = Session.mainMenu(storage:try XCTUnwrap(UserDefaults(suiteName:name)))
        reopened.chooseMode(.trial); reopened.enterGarage(); reopened.startEvent()
        XCTAssertFalse(reopened.guide)
        XCTAssertTrue(reopened.automaticLean)
        XCTAssertEqual(reopened.track.electricPower,.training)
        reopened.pauseMenu(); reopened.performEventAction(.assists); reopened.applyElectricPower(.full)
        XCTAssertEqual(reopened.trial.records.fastest.first?.time,28)
        reopened.leaveEvent(); reopened.chooseMode(.trial); reopened.enterGarage(); reopened.prepareVehicle(.four); reopened.startEvent()
        XCTAssertNil(reopened.trial.records.fastest.first)
    }

    func testAutoLeanUsesCoachedEntryWindowAndHonoursManualInput() {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.trial); s.enterGarage(); s.startEvent()
        s.automaticLean = true
        let lap = s.course.lap
        var leanedLeft = false, leanedRight = false
        for i in stride(from:0,to:lap.samples.count,by:2) {
            let p = lap.samples[i]
            let car = Drive(rolling:lap,at:p.station)
            let command = s.leanCommand(for:car,manual:0)
            if command != 0 {
                XCTAssertEqual(AutoLean.quarter.command(for:car,course:s.course),command*0.25,accuracy:0.00001)
                XCTAssertGreaterThan(command*car.motion.lateral,0)
                XCTAssertLessThanOrEqual(abs(command),0.55)
                leanedLeft = leanedLeft || command < 0
                leanedRight = leanedRight || command > 0
            }
            XCTAssertEqual(s.leanCommand(for:car,manual:-0.25),-0.25)
        }
        XCTAssertTrue(leanedLeft && leanedRight)
        XCTAssertEqual(s.leanCommand(for:s.drive,manual:0),0)
        s.automaticLean = false
        XCTAssertTrue(lap.track.corners.allSatisfy { s.leanCommand(for:Drive(rolling:lap,at:$0.start),manual:0) == 0 })
    }

    func testRemovedTracksAreUnavailableEvenInCircuitLab() {
        let s = Session.mainMenu(storage:nil)
        let removed: [EventTrack] = [.kart(.indoor),.kart(.outdoor),.kart(.saltpan)] + GrandPrix.allCases.map(EventTrack.gp)
        for lab in [false,true] {
            s.circuitLab = lab
            s.chooseMode(.race)
            for item in removed {
                XCTAssertFalse(EventTrack.all.contains(item))
                XCTAssertFalse(s.permitsTrack(item))
                XCTAssertNil(EventTrack.onlineChoice(item.name,reverse:false))
                s.pickTrack(item)
                XCTAssertEqual(s.eventTrack,.kart(.hindmarsh))
            }
        }
    }
}
