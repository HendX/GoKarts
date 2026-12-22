import XCTest
import simd
@testable import Apex
import RacingCore

final class PersonalSplitTests: XCTestCase {
    func testLiveAndSectorSplitsFollowTheDriversCleanPBThroughTheFinish() throws {
        let name = "ApexTests-"+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { storage.removePersistentDomain(forName:name) }
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var drive = Drive(lap)
        let box = lap.track.gridBox(1)
        drive.gridLane(box.lane,station:box.station)
        drive.startClock()
        let timing = TimeTrial(drive,pace:.solo,storage:storage,race:true)
        func step(_ speed: Float) {
            let p = drive.pose, target = lap.pose(at:p.station+2.4).point-p.point
            let angle = atan(2*lap.vehicle.wheelbase*dot(target,left(p.forward))/max(1,length_squared(target)))
            let laps = drive.laps
            drive.advance(1/60,Controls(steering:-angle/0.46,gas:p.speed < speed ? 1 : 0),digital:false)
            timing.update(drive,finished:drive.laps != laps)
        }
        // Independently time a point between the sector gates on the standing lap.
        let station = lap.track.length*0.45
        var reference = Float.zero
        for _ in 0..<16000 where drive.laps == 0 {
            let x = drive.distanceRun, t = drive.elapsed
            step(5)
            if x < station && drive.distanceRun >= station {
                reference = lerp(t,drive.elapsed,(station-x)/(drive.distanceRun-x))
                XCTAssertNil(timing.personalDelta(drive))
            }
        }
        let first = try XCTUnwrap(timing.records.fastest.first)
        let firstTrace = try XCTUnwrap(timing.personalReference)
        XCTAssertNil(timing.lastCornerLap)
        XCTAssertTrue(timing.cornerSplits.isEmpty)
        XCTAssertGreaterThan(reference,0)
        XCTAssertNil(timing.best)
        XCTAssertNil(timing.displayedSector(2,elapsed:drive.elapsed)?.personalDelta)
        let reloaded = TimeTrial(Drive(lap),pace:.pro,storage:storage)
        var compared = false
        for _ in 0..<16000 where drive.laps == 1 {
            let x = drive.distanceRun
            step(7)
            if x < station && drive.distanceRun >= station {
                let live = try XCTUnwrap(timing.personalDelta(drive))
                XCTAssertEqual(live,drive.elapsed-reference,accuracy:0.035)
                XCTAssertLessThan(live,0)
                XCTAssertEqual(reloaded.personalDelta(drive),live)
                XCTAssertNotEqual(reloaded.delta(drive),live)
                let sector = try XCTUnwrap(timing.displayedSector(0,elapsed:drive.elapsed))
                XCTAssertEqual(try XCTUnwrap(sector.personalDelta),sector.time-first.sectors[0],accuracy:0.001)
                compared = true
            }
        }
        XCTAssertTrue(compared)
        let second = try XCTUnwrap(timing.records.fastest.first)
        XCTAssertLessThan(second.time,first.time)
        XCTAssertEqual(try XCTUnwrap(timing.personalDelta(drive,finished:true)),second.time-first.time,accuracy:0.001)
        for i in 0..<3 {
            let held = try XCTUnwrap(timing.displayedSector(i,elapsed:drive.elapsed))
            XCTAssertEqual(try XCTUnwrap(held.personalDelta),second.sectors[i]-first.sectors[i],accuracy:0.001)
        }
        step(6)
        let ghost = try XCTUnwrap(timing.best)
        XCTAssertEqual(timing.lastCornerLap,2)
        XCTAssertEqual(timing.lastCornerSplits.map(\.id),lap.track.corners.map(\.number))
        for split in timing.lastCornerSplits {
            let turn = split.turn
            let deficitIn = ghost.time(at:turn.start)-firstTrace.time(at:turn.start)
            let deficitOut = ghost.time(at:turn.end)-firstTrace.time(at:turn.end)
            XCTAssertEqual(split.delta,deficitOut-deficitIn,accuracy:0.001)
        }
        XCTAssertEqual(try XCTUnwrap(timing.personalDelta(drive)),drive.elapsed-ghost.time(at:drive.distanceRun),accuracy:0.001)
        for _ in 0..<4000 where timing.cornerSplits.isEmpty { step(4) }
        let slow = try XCTUnwrap(timing.recentCorner(drive))
        XCTAssertEqual(slow.id,lap.track.corners.first?.number)
        XCTAssertGreaterThan(slow.delta,0)
        drive.carContact(displacement:.zero,impulse:.zero,closing:1)
        step(4)
        XCTAssertNil(timing.recentCorner(drive))
        XCTAssertTrue(timing.cornerSplits.isEmpty)
        XCTAssertEqual(timing.lastCornerLap,2)
        let secondPlayer = TimeTrial(Drive(lap),storage:storage,race:true,player:2)
        XCTAssertNil(secondPlayer.personalDelta(drive))
        let outLap = TrialRunIn(lap).startingDrive(lap)
        XCTAssertNil(timing.personalDelta(outLap))
    }

    func testOlderPBWithOnlySectorTimesStillShowsMeasuredGateSplits() throws {
        let name = "ApexTests-"+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { storage.removePersistentDomain(forName:name) }
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let key = "apex.trial.v2."+lap.timingCombo
        var records = LapRecords()
        records.insert(TimedLap(time:15,sectors:[4,5,6]))
        storage.set(try PropertyListEncoder().encode(records),forKey:key+".times")
        storage.set(try PropertyListEncoder().encode(Ghost(target:lap,pace:0.6,standing:true)),forKey:key)
        var drive = Drive(lap)
        let timing = TimeTrial(drive,storage:storage)
        for _ in 0..<8000 where timing.splits.isEmpty {
            let p = drive.pose, target = lap.pose(at:p.station+2.4).point-p.point
            let angle = atan(2*lap.vehicle.wheelbase*dot(target,left(p.forward))/max(1,length_squared(target)))
            drive.advance(1/60,Controls(steering:-angle/0.46,gas:p.speed < 6 ? 1 : 0),digital:false)
            timing.update(drive,finished:false)
        }
        XCTAssertNil(timing.personalDelta(drive))
        XCTAssertTrue(timing.cornerSplits.isEmpty)
        let split = try XCTUnwrap(timing.displayedSector(0,elapsed:drive.elapsed))
        XCTAssertEqual(try XCTUnwrap(split.personalDelta),split.time-4,accuracy:0.001)
    }
}
