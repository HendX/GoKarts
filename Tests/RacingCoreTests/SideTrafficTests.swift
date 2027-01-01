import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class SideTrafficTests: XCTestCase {
    func testPackRetainsDistinctBearingsInEitherOrder() {
        let track = Circuit(.hindmarsh)
        let car = Lap(track,.electric).pose(at:0)
        let offsets = [V(0,1.65),V(0,-1.65),V(-3,1.65),V(-3,-1.65),V(-3,0),V(-5.8,0.1)]
        func pack(_ points: [V]) -> SideTraffic {
            var sense = SideTraffic()
            for p in points {
                var other = car
                other.point += car.forward*p.x+left(car.forward)*p.y
                sense.consider(other,velocity:.zero,from:car,travelling:.zero,vehicle:.electric,track:track)
            }
            return sense
        }
        for half in [V(230,105),V(470,314),V(608,324)] {
            let signals = pack(offsets).signals(half:half)
            XCTAssertEqual(signals,pack(offsets.reversed()).signals(half:half))
            XCTAssertEqual(signals.count,5)
            XCTAssertTrue(signals.allSatisfy { $0.range < 4 })
            for (i,s) in signals.enumerated() {
                for peer in signals.dropFirst(i+1) {
                    XCTAssertGreaterThanOrEqual(distance(s.location(half:half),peer.location(half:half)),48)
                }
            }
        }
    }

    func testMovingFollowerFadesWithoutMovingPrimaryWarning() {
        let track = Circuit(.hindmarsh)
        let car = Lap(track,.electric).pose(at:0)
        for half in [V(230,105),V(470,314),V(608,324)] {
            var last: Float = 0
            for tick in 0...240 {
                var traffic = SideTraffic()
                for offset in [V(-2.6,0),V(-5.5,Float(tick)*0.02)] {
                    var peer = car
                    peer.point += car.forward*offset.x+left(car.forward)*offset.y
                    traffic.consider(peer,velocity:.zero,from:car,travelling:.zero,vehicle:.electric,track:track)
                }
                let signals = traffic.signals(half:half)
                XCTAssertEqual(signals.first?.opacity,1)
                let alpha = signals.dropFirst().first?.opacity ?? 0
                XCTAssertLessThan(abs(alpha-last),0.09)
                last = alpha
            }
        }
    }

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
