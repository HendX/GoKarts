import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class SideTrafficTests: XCTestCase {
    func testSidesAndCrossingWindows() {
        let track = Circuit(world:.nuriootpa)
        var car = Lap(track,.two).pose(at:0)
        car.forward = V(1,0)
        var sense = SideTraffic()
        func report(_ p: V, _ v: V = .zero, station: Float = 0) {
            var other = car
            other.point += p
            other.station = station
            sense.consider(other,velocity:v+V(10,0),from:car,travelling:V(10,0),vehicle:.two,track:track)
        }
        report(V(-4,0))
        XCTAssertEqual(sense.rear?.bearing ?? 0,.pi/2,accuracy:0.001)
        let far = sense.rear?.proximity ?? 1
        report(V(-2,0))
        XCTAssertGreaterThan(sense.rear?.proximity ?? 0,far)
        var peer = SprintRace(Lap(track,.two)).entrants[0]
        peer.pose = car
        peer.pose.point += V(-2,-1.7)
        let aim = SideTraffic.checkTarget([peer],from:car,track:track,retain:nil)
        XCTAssertLessThan(aim?.angle ?? 0,-0.5)
        peer.pose.point = car.point+V(2,0)
        XCTAssertNil(SideTraffic.checkTarget([peer],from:car,track:track,retain:peer.number))
        report(V(2.5,0),V(-5,0))
        report(V(1,1.5),station:track.length/2)
        // The passing kart will clear our nose before it changes lanes.
        report(V(2.6,2.2),V(4,-4))
        XCTAssertNil(sense.port)
        report(V(1,2.2),V(0,0.5))
        XCTAssertEqual(sense.port,.init(urgent:false,along:1,lateral:2.2))
        report(V(-1,-2.2),V(0,2),station:track.length-1)
        XCTAssertEqual(sense.starboard,.init(urgent:true,along:-1,lateral:-2.2))
        report(V(-0.3,-2.4))
        XCTAssertEqual(sense.starboard,.init(urgent:true,along:-1,lateral:-2.2))
        report(V(2.7,2.1),V(-4,-3))
        XCTAssertEqual(sense.port?.urgent,true)
    }
}
