import XCTest
import simd
@testable import RacingCore

final class GridAccessTests: XCTestCase {
    // Begin on the racing surface with the steering straight. Include
    // both approaches so a centreline teleport cannot mask a bad join.
    private func follow(_ drive: inout Drive, _ path: [V], stop: Bool = false,
                        file: StaticString = #filePath, line: UInt = #line) {
        var index = 0
        var seen = false
        for _ in 0..<13000 {
            let p = drive.pose
            while index < path.count-1 && distance_squared(p.point,path[index+1]) < distance_squared(p.point,path[index]) { index += 1 }
            if index == path.count-1 || (stop && drive.atReturnBay && distance(p.point,path.last!) < 2.5) { break }
            var j = index+1
            while j < path.count-1 && distance(p.point,path[j]) < 3.15 { j += 1 }
            let d = path[j]-p.point
            let steer = -atan(2*drive.lap.vehicle.wheelbase*dot(d,left(p.forward))/max(0.01,length_squared(d)))/0.46
            drive.advance(1/120,Controls(steering:steer,gas:clamp((3.2-p.speed)*0.8+0.12),brake:clamp((p.speed-3.45)*0.5)),digital:false)
            seen = seen || drive.inPitLane
        }
        let tag = drive.lap.track.name
        XCTAssertTrue(seen,tag,file:file,line:line)
        XCTAssertLessThan(distance(drive.pose.point,path.last!),stop ? 2.6 : 1.2,tag,file:file,line:line)
        XCTAssertEqual(drive.impactCount,0,tag,file:file,line:line)
        XCTAssertFalse(drive.wrongWay,tag,file:file,line:line)
        XCTAssertEqual(drive.laps,0,tag,file:file,line:line)
        XCTAssertFalse(drive.contactSectors.isEmpty,tag,file:file,line:line)
    }

    func testGridConnectionsFromTheRacingSurface() throws {
        let circuits = [Circuit(world:.nuriootpa), Circuit(world:.pooraka), Circuit(world:.pooraka).reversed()] + KartLayout.allCases.filter { $0.venue == .monarto }.flatMap {
            [Circuit(kartLayout:$0),Circuit(kartLayout:$0,anticlockwise:true)]
        }
        for t in circuits {
            let lap = Lap(t,.two)
            let lane = try XCTUnwrap(lap.pitLane)
            let a = lane.path.first!, b = lane.departure.last ?? lane.path.last!
            let start = lane.gridStation(a.point,track:t), finish = lane.gridStation(b.point,track:t)
            XCTAssertGreaterThan(dot(t.section(start).forward,a.forward),0.995,t.name)
            XCTAssertGreaterThan(dot(t.section(finish).forward,b.forward),0.995,t.name)
            let approach = (1...16).reversed().map { t.section(start-Float($0)).point }
            let departure = (1...16).map { t.section(finish+Float($0)).point }
            var drive = Drive(lab:lap,station:start-16,offset:0,heading:0,speed:3)
            if lane.departure.isEmpty {
                follow(&drive,approach+lane.path.map(\.point)+departure)
            } else {
                follow(&drive,approach+lane.path.map(\.point),stop:true)
                XCTAssertTrue(drive.atReturnBay)
                drive.advance(1,Controls(brake:1),digital:false)
                XCTAssertTrue(drive.atReturnBay)
                drive.advance(0.2,Controls(),digital:false)
                XCTAssertEqual(drive.transferHold,0)
                drive.advance(1.6,Controls(brake:1),digital:false)
                XCTAssertFalse(drive.inReverse)
                XCTAssertLessThan(distance(drive.pose.point,lane.departure.first!.point),0.1)
                XCTAssertTrue(drive.inPitLane)
                XCTAssertFalse(lap.edges.onPavement((lane.path.last!.point+lane.departure.first!.point)/2))
                follow(&drive,lane.departure.map(\.point)+departure)
            }
            XCTAssertFalse(drive.inPitLane)
        }
    }
}
