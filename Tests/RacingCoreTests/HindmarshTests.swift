import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class HindmarshTests: XCTestCase {
    func testLayoutAndBarrierClearance() {
        let track = Circuit(.hindmarsh)
        XCTAssertEqual(track.width,5.5)
        XCTAssertEqual(track.wallOffset,2.75)
        XCTAssertEqual(track.kerbStart+track.kerbWidth,track.wallOffset,accuracy:0.0001)
        XCTAssertFalse(track.hasKerb(at:track.corners[0].apex))
        for i in [8,10] {
            XCTAssertLessThan(abs(track.corners[i+1].start-track.corners[i].end),track.step)
        }
        XCTAssertEqual(track.length,300)
        XCTAssertEqual(track.corners.map(\.number),Array(1...13))
        XCTAssertEqual(track.corners.map(\.sign),[1,1,1,-1,-1,-1,1,1,1,1,-1,-1,1])
        var measured: Float = 0, separation: Float = 100
        for i in track.road.indices {
            let a = track.road[i], b = track.road[track.index(i+1)]
            measured += distance(a.point,b.point)
            XCTAssertGreaterThan(dot(a.forward,b.forward),0.99)
            for j in (i+1)..<track.count where abs(track.delta(track.station(i),track.station(j))) > 10 {
                separation = min(separation,distance(track.road[j].point,a.point))
            }
        }
        XCTAssertEqual(measured,300,accuracy:0.1)
        XCTAssertGreaterThan(separation,track.width+0.5)
        XCTAssertEqual(track.section(0).forward,V(1,0))
        XCTAssertLessThan(track.section(-1).point.x,0)
    }

    func testElectricLimitAndSignals() {
        let s = Session()
        s.select(.hindmarsh)
        XCTAssertEqual(s.vehicle,.electric)
        let limit: Float = 50/3.6
        XCTAssertEqual(s.track.speedLimit(s.vehicle),limit,accuracy:0.001)
        XCTAssertEqual(s.course.lap.samples.map(\.speed).max()!,limit,accuracy:0.001)
        XCTAssertEqual(Circuit(.indoor).speedLimit(.electric),Vehicle.electric.topSpeed)
        var drive = Drive(s.course.lap,start:s.course.lap.pose(at:0),speed:limit)
        drive.advance(0.3,Controls(gas:1),digital:false)
        XCTAssertEqual(drive.pose.speed,limit,accuracy:0.001)
        XCTAssertTrue(s.scene.staticMeshes.contains { $0 === s.course.pausedLights })
        s.setMode(true)
        XCTAssertTrue(s.scene.staticMeshes.contains { $0 === s.course.runningLights })
        s.camera = .map
        XCTAssertFalse(s.scene.staticMeshes.contains { $0 === s.course.roof })
        for m in [s.course.landscape,s.course.roof,s.course.runningLights,s.course.pausedLights] {
            XCTAssertFalse(m.vertices.isEmpty)
            XCTAssertTrue(m.vertices.allSatisfy { $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite })
        }
    }

    func testFirstLeftLiftsFromWideAcrossTimingLine() throws {
        let session = Session(learn:true)
        let lap = session.course.lap, track = lap.track
        let c = track.corners[0], previous = try XCTUnwrap(track.corners.last)
        let entry = CornerStudy(lap,c)
        let lift = c.apex - (try XCTUnwrap(entry.liftDistance))
        XCTAssertLessThan(lift,0)
        XCTAssertNil(entry.brakingDistance)
        XCTAssertLessThan(lap.pose(at:lift).point.y,-track.width/4)
        XCTAssertGreaterThan(lap.pose(at:lift-1).input.gas,0.08)
        XCTAssertLessThan(lap.pose(at:lift+1).input.gas,0.08)
        XCTAssertGreaterThan(lap.pose(at:c.apex).kmh,lap.pose(at:lift).kmh*4/5)
        XCTAssertLessThan(lap.pose(at:c.apex).speed,lap.pose(at:lift).speed)
        for p in lap.samples where p.station >= previous.end || p.station <= c.end {
            XCTAssertLessThan(p.input.brake,0.001)
            let curve = abs(tan(p.input.steering*0.46))/lap.vehicle.wheelbase
            XCTAssertLessThanOrEqual(p.speed*p.speed*curve,lap.vehicle.lateral(p.speed)*track.venue.grip)
        }
        for topic in [Topic.line,.brake] {
            session.startLesson(topic,turn:c)
            let run = try XCTUnwrap(session.study)
            XCTAssertLessThan(run.start,lift)
            XCTAssertNotNil(run.b.brakingDistance)
            session.scrubLesson((lift+1-run.start)/(run.end-run.start))
            XCTAssertEqual(session.pose.phase,"Coast")
        }
        session.setMode(false)
        session.seek(0)
        XCTAssertTrue(session.advice.contains("ease off"))
    }

    func testManualPhysicsCanCarryTheFirstLeftWithoutBraking() throws {
        let track = Circuit(.hindmarsh), lap = Lap(track,.electric), c = track.corners[0]
        let start = lap.pose(at:c.apex - (try XCTUnwrap(CornerStudy(lap,c).liftDistance)))
        // Start at the rolling approach speed and steer using pure pursuit.
        // No forced path, speed correction, braking or position resets.
        for look: Float in [3.5,5,6] {
            var drive = Drive(lap,start:start,speed:start.speed)
            var cleared = false
            for _ in 0..<350 {
                let s = drive.pose.station
                if track.delta(c.end,s) >= 7 { cleared = true; break }
                let d = lap.pose(at:s+look).point-drive.pose.point
                let curvature = 2*dot(left(drive.pose.forward),d)/length_squared(d)
                let steer = -atan(curvature*lap.vehicle.wheelbase)/0.46
                let input = Controls(steering:steer,gas:lap.pose(at:s).input.gas)
                drive.advance(1/60,input,digital:false)
                XCTAssertEqual(drive.contact,0)
                XCTAssertEqual(drive.pose.input.brake,0)
                XCTAssertLessThan(distance(drive.pose.point,lap.pose(at:drive.pose.station).point),0.5)
            }
            XCTAssertTrue(cleared)
        }
    }

    func testLinkedCornersAndSourceCoverage() {
        let track = Circuit(.hindmarsh), lap = Lap(track,.electric)
        let c = track.corners
        XCTAssertTrue(c.allSatisfy { !Hindmarsh.cue($0).isEmpty })
        XCTAssertGreaterThan(CornerStudy(lap,c[1]).apexOffset,0)
        XCTAssertGreaterThan(CornerStudy(lap,c[6]).apexOffset,0)
        for p in lap.samples where p.station >= c[5].apex && p.station < c[6].apex {
            XCTAssertLessThan(p.input.brake,0.001)
        }
        XCTAssertLessThan(lap.pose(at:c[6].apex).speed,lap.pose(at:c[5].apex).speed)
        XCTAssertNotNil(CornerStudy(lap,c[3]).brakingDistance)
    }

    func testSameKartRecalculatesBothLines() {
        let s = Session(learn:true)
        XCTAssertEqual(s.track.venue,.hindmarsh)
        XCTAssertEqual(s.study?.topic,.line)
        let c = s.track.corners.last!
        s.startLesson(.line,turn:c)
        let trial = s.course.kartOnFormulaLine!
        XCTAssertEqual(trial.vehicle,.electric)
        XCTAssertEqual(trial.samples.map(\.point),s.course.reference.samples.map(\.point))
        XCTAssertNotEqual(trial.duration,s.course.reference.duration)
        XCTAssertLessThanOrEqual(trial.samples.map(\.kmh).max()!,50)
        let run = s.study!, onFormula = run.trial!
        XCTAssertGreaterThan(onFormula.cornerTime,run.a.cornerTime)
        XCTAssertGreaterThan(onFormula.exitSpeed,run.a.exitSpeed)
        XCTAssertGreaterThan(onFormula.timeToNext,onFormula.cornerTime)
        XCTAssertGreaterThan(onFormula.cornerDistance,run.a.cornerDistance)
        s.sameKart = true
        s.select(vehicle:.formula)
        XCTAssertEqual(s.course.kartOnFormulaLine?.vehicle,.electric)
        s.select(vehicle:.four)
        XCTAssertNil(s.study?.trial)
        XCTAssertFalse(s.sameKart)
    }
}
