import XCTest
import simd
@testable import RacingCore

final class LapTests: XCTestCase {
    func testAllDemonstrations() {
        for venue in Venue.allCases {
            let track = Circuit(venue)
            for vehicle in Vehicle.allCases {
                let lap = Lap(track,vehicle)
                let entry = CornerStudy(lap,track.corners[0])
                if (venue == .hindmarsh || venue == .joondalup) && vehicle == .four {
                    // Both GX270 approaches are flat from the previous exit.
                    // Prove that with the trace before expecting no marker.
                    let apex = track.corners[0].apex
                    let span = wrap(apex-track.corners.last!.end,track.length)
                    for step in 0...Int(span/track.step) {
                        let input = lap.pose(at:apex-Float(step)*track.step).input
                        XCTAssertGreaterThan(input.gas,0.99)
                        XCTAssertLessThan(input.brake,0.01)
                    }
                    XCTAssertNil(entry.slowingDistance)
                } else { XCTAssertNotNil(entry.slowingDistance,"\(venue) / \(vehicle)") }
                XCTAssertTrue(lap.samples.contains { $0.input.brake > 0.03 })
                for (i,a) in lap.samples.enumerated() {
                    XCTAssertGreaterThan(a.speed, 2)
                    XCTAssertLessThanOrEqual(a.speed, vehicle.topSpeed+0.01)
                    XCTAssertLessThan(distance(track.road[i].point,a.point),track.width/2-vehicle.clearance)
                    XCTAssertGreaterThan(dot(a.forward,track.road[i].forward),0.7)
                    XCTAssertEqual(a.input.gas*a.input.brake,0,accuracy:0.001)
                    let mid = lap.pose(at:a.station+track.step/2).input
                    XCTAssertEqual(mid.gas*mid.brake,0)
                    XCTAssertGreaterThan(lap.times[i+1],lap.times[i])
                    XCTAssertLessThan(distance(a.point,lap.pose(time: lap.time(at: a.station)).point),0.002)
                }
                XCTAssertEqual(lap.pose(time: lap.duration).point,lap.samples[0].point)
            }
        }
    }

    func testManualDriveAndBarrier() {
        let track = Circuit(.outdoor), lap = Lap(track,.four)
        var drive = Drive(lap)
        drive.advance(1,Controls(),digital:true)
        XCTAssertEqual(drive.elapsed,0)
        drive.advance(2,Controls(gas:1),digital:true)
        let speed = drive.pose.speed
        // A 19.1 Nm GX270, geared for 3600 rpm at 19 m/s, puts about
        // 1.44 m/s² into a loaded 210 kg kart after rolling resistance.
        XCTAssertEqual(speed,2.7,accuracy:0.35)
        drive.advance(0.25,Controls(brake:1),digital:true)
        XCTAssertLessThan(drive.pose.speed,speed)
        var hit = false
        for _ in 0..<1000 {
            drive.advance(1/60,Controls(steering:1,gas:1), digital:true)
            hit = hit || drive.contact > 0
            XCTAssertLessThanOrEqual(distance(drive.pose.point,track.section(drive.pose.station).point),track.wallOffset-0.66)
        }
        XCTAssertTrue(hit)
    }
}

extension LapTests {
    func testUSBMapping() throws {
        let idle: [Float] = [.nan,0.5,1,0]
        XCTAssertNil(AxisBinding.learn(from:idle,to:[0,0.52,0.99,0]))
        let brake = try XCTUnwrap(AxisBinding.learn(from:idle,to:[0,0.51,0.33,0]))
        XCTAssertEqual(brake.index,2)
        XCTAssertEqual(brake.read(0.2,steering:false,gain:2),0.8,accuracy:0.001)
        let steering = try XCTUnwrap(AxisBinding.learn(from:idle,to:[0,0.25,1,0]))
        XCTAssertEqual(steering.read(0.75,steering:true,gain:2),-1)
        XCTAssertEqual(steering.read(0.3,steering:true,gain:1),0.4,accuracy:0.001)
    }

    func testCornerStudy() throws {
        let track = Circuit(.outdoor), turn = track.corners[0]
        let a = CornerStudy(Lap(track,.four),turn), b = CornerStudy(Lap(track,.formula),turn)
        XCTAssertGreaterThan(try XCTUnwrap(b.brakingDistance),try XCTUnwrap(a.brakingDistance))
        XCTAssertGreaterThan(b.apexOffset,a.apexOffset)
        XCTAssertGreaterThan(b.exitSpeed,a.exitSpeed)
    }

    func testDrivingFullLaps() {
        for venue in Venue.allCases {
            let track = Circuit(venue)
            let lap = Lap(track,.four)
            var drive = Drive(lap)
            // A low-speed pure pursuit driver exercises the actual analogue
            // input path, physics and lap counter without teleporting the kart.
            for _ in 0..<Int((track.length/6+10)*60) {
                let target = lap.pose(at:drive.pose.station+3.5)
                let d = target.point-drive.pose.point
                let curve = 2*dot(d,left(drive.pose.forward))/max(1,length_squared(d))
                let steer = -atan(curve*lap.vehicle.wheelbase)/0.46
                drive.advance(1/60,Controls(steering:steer,gas:drive.pose.speed < 7 ? 1 : 0),digital:false)
                if drive.laps == 1 { break }
            }
            XCTAssertEqual(drive.laps,1)
            XCTAssertGreaterThan(drive.lastTime ?? 0,lap.duration,venue.label)
            XCTAssertEqual(drive.best,drive.lastWasClean ? drive.lastTime : nil,venue.label)
        }
    }
}
