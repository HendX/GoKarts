import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class IndoorCircuitTests: XCTestCase {
    func testPedalsPivotIndependentlyAndRemainUnderBoots() {
        for side: Float in [-1,1] {
            let rest = KartPedalPose(side:side,pressure:0)
            var last = rest.face.y
            for pressure: Float in [0.1,0.35,0.70,1] {
                let p = KartPedalPose(side:side,pressure:pressure)
                XCTAssertEqual(rest.pivot,p.pivot)
                XCTAssertEqual(rest.heel.z,p.heel.z)
                XCTAssertEqual(distance(rest.heel,rest.toe),distance(p.heel,p.toe),accuracy:0.0001)
                XCTAssertGreaterThan(p.face.y,last)
                XCTAssertEqual(distance(p.face,p.pivot),distance(rest.face,rest.pivot),accuracy:0.0001)
                XCTAssertEqual(dot(p.toe-p.face,p.normal),0.014,accuracy:0.0001)
                XCTAssertGreaterThan(p.ankle.z,p.heel.z)
                last = p.face.y
            }
        }
    }

    func testTimingAndMeasuredGateGeometry() throws {
        let check = P1Accuracy()
        let t = check.benchmark.lap.track
        XCTAssertTrue((0...0.5).contains(t.corners[7].start-t.corners[6].end))
        let times = try XCTUnwrap(check.benchmark.drivenLaps().last).apexTimes
        XCTAssertEqual(times.count,13)
        XCTAssertTrue((1.0...1.8).contains(times[7]-times[5]))
        let gate = P1Accuracy.Gate(name:"Stripe",fromTurn:13,throughTurn:1,left:V(0,2.75),right:V(0,-2.75))
        XCTAssertNoThrow(try check.spatial([gate],surveyed:true))
        XCTAssertEqual(P1Accuracy.crossing([V(-2,0),V(0,0),V(3,0)],gate),0.5)
        XCTAssertNil(P1Accuracy.crossing([V(-2,0),V(2,0),V(-2,0)],gate))
        let reversed = P1Accuracy.Gate(name:"Reversed",fromTurn:13,throughTurn:1,left:gate.right,right:gate.left)
        XCTAssertThrowsError(try check.spatial([reversed],surveyed:true))
        XCTAssertThrowsError(try check.spatial([],surveyed:true))
        XCTAssertThrowsError(try check.spatial([.init(name:"Outside",fromTurn:1,throughTurn:2,left:V(500,-1),right:V(500,1))],surveyed:true))
    }

    func testIndoorLayoutsAndFleetActuallyDriveCleanLaps() throws {
        for (venue,expected,count) in [(Venue.auscarts,Float(450),12),(.fortWayne,Float(1609.344/7),4)] {
            let circuit = Circuit(venue)
            XCTAssertTrue(EventTrack.sites.contains(.kart(venue)))
            let metres = circuit.road.indices.reduce(Float(0)) {
                $0+distance(circuit.road[$1].point,circuit.road[circuit.index($1+1)].point)
            }
            XCTAssertEqual(metres,expected,accuracy:0.18)
            XCTAssertEqual(circuit.corners.count,count)
            for c in circuit.corners { XCTAssertGreaterThan(c.radius,circuit.width/2+0.45) }
            var indoors = circuit
            indoors.conditions = TrackConditions(.wet,tyres:.rain)
            XCTAssertEqual(indoors.conditions,TrackConditions())
            let runs = P1Benchmark(Lap(circuit,.four)).drivenLaps()
            XCTAssertEqual(runs.count,3)
            XCTAssertTrue(runs.allSatisfy(\.clean))
            let flying = try XCTUnwrap(runs.last)
            XCTAssertEqual(flying.apexTimes.count,count)
            XCTAssertLessThanOrEqual(flying.maximum,circuit.speedLimit(.four)*3.6+0.01)
        }
        let melbourne = Circuit(.auscarts)
        XCTAssertEqual(melbourne.grip,Circuit(.hindmarsh).grip)
        XCTAssertEqual(melbourne.surface,.indoorAsphalt)
        XCTAssertEqual(melbourne.corners[6].sign,1)
        XCTAssertEqual(melbourne.corners[7].sign,-1)
        let apex = melbourne.section(melbourne.corners[0].apex)
        XCTAssertGreaterThan(melbourne.height(at:apex.across(-2)),melbourne.height(at:apex.across(2)))
        XCTAssertLessThan(KartSurface.prepared.grooveGrip(outside:1),KartSurface.prepared.grooveGrip(outside:0))
        XCTAssertEqual(KartSurface.sealed.grooveGrip(outside:1),1)
    }

    func testMelbourneMatchesIllustratedGatesAndSequence() throws {
        let track = Circuit(.auscarts), corners = track.corners, lap = Lap(track,.four)
        let report = P1Accuracy(benchmark:P1Benchmark(lap))
        let errors = try report.spatial(P1Accuracy.melbourneGates,surveyed:false,project:track.melbourneIllustrationPoint)
        XCTAssertLessThan(errors.centreRMS,17) // Percent of the drawn road width.
        XCTAssertLessThan(errors.widthRMS,35)
        XCTAssertEqual(corners[1].sign,corners[2].sign)
        XCTAssertLessThan(corners[2].radius,corners[1].radius)
        let hairpin = corners[3]
        var rotation: Float = 0
        for i in Int(hairpin.start/track.step)..<Int(hairpin.end/track.step) {
            let a = track.road[i].forward, b = track.road[i+1].forward
            rotation += atan2(dot(left(a),b),dot(a,b))
        }
        XCTAssertGreaterThan(abs(rotation),.pi)
        XCTAssertEqual(track.timingLayout,track.name+".layout3.rental2")
        for direction in [track,track.reversed()] {
            XCTAssertNil(Lap(direction,.electric).pitLane)
            XCTAssertNil(Lap(direction,.four).pitLane)
        }
        let sweeper = corners[10]
        let flatRun = try XCTUnwrap(P1Benchmark(lap).drivenLaps(count:2,fullThrottle:(sweeper.start-8)...sweeper.end).last)
        XCTAssertTrue(flatRun.clean && flatRun.stayedOnRoad)
        let reverse = try XCTUnwrap(P1Benchmark(Lap(track.reversed(),.four)).drivenLaps().last)
        XCTAssertTrue(reverse.clean && reverse.stayedOnRoad)
        XCTAssertEqual(reverse.apexTimes.count,12)
    }

    func testPreparedGrooveChangesAnActualBrakeStop() {
        let circuit = Circuit(.fortWayne), lap = Lap(circuit,.four)
        func stop(offset: Float) -> Float {
            let road = circuit.section(0)
            var start = lap.pose(at:0)
            let groove = dot(start.point-road.point,left(road.forward))
            let sign: Float = groove >= 0 ? -1 : 1
            start.point = road.across(groove+sign*offset)
            start.forward = road.forward
            var drive = Drive(lap,start:start,speed:9)
            for _ in 0..<480 where drive.pose.speed > 0.05 {
                drive.advance(1/120,Controls(brake:1),digital:false)
            }
            XCTAssertLessThan(drive.pose.speed,0.06)
            XCTAssertFalse(drive.touchedWall)
            return drive.motion.wheelTravel
        }
        XCTAssertGreaterThan(stop(offset:2.0),stop(offset:0)+0.2)
    }

    func testShaftPowerBoundsAndTwoStrokePowerBand() {
        let melbourne = Circuit(.auscarts)
        for speed in stride(from:Float(1),through:15.2,by:0.2) {
            let force = melbourne.referenceMass(.four)*melbourne.power(.four,at:speed)
            XCTAssertLessThanOrEqual(force*speed,6.5*745.7*0.88)
        }
        for v in stride(from:Float(1),through:31.8,by:0.25) {
            XCTAssertLessThanOrEqual(Vehicle.two.power(v)*165*v,22000*0.93)
        }
        XCTAssertGreaterThan(Vehicle.two.power(20),Vehicle.two.power(5))
        XCTAssertGreaterThan(Vehicle.electric.power(1),Vehicle.electric.power(10))
        XCTAssertEqual(melbourne.speedLimit(.four)*3.6,55,accuracy:0.01)
    }

    func testGT5RLaunchBuildsRevsBeforeClutchLockAndRemainsDistinctFromRT8() throws {
        let venue = EventTrack.kart(.auscarts)
        let track = venue.circuit(reverse:false,terrain:nil)
        XCTAssertEqual(venue.garageLabel(for:.four).name,"Sodi GT5 R")
        XCTAssertEqual(venue.garageLabel(for:.rt8).name,"Sodi RT8")
        var previous: Float = 0
        for kmh in [0,5,10,15,20,25,30,40,50,55] {
            let rpm = try XCTUnwrap(track.kartRPM(.four,speed:Float(kmh)/3.6,throttle:1))
            XCTAssertGreaterThan(rpm,previous+25)
            previous = rpm
        }
        XCTAssertEqual(previous,3600,accuracy:1)
        let gt5 = try XCTUnwrap(KartPerformance(track:track,vehicle:.four).to30)
        let rt8 = try XCTUnwrap(KartPerformance(track:track,vehicle:.rt8).to30)
        XCTAssertTrue((6.6...7.1).contains(gt5))
        XCTAssertGreaterThan(gt5,rt8+1.5)
    }
}
