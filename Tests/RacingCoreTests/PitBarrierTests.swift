import XCTest
import RacingCore
import simd
@testable import Apex

final class PitBarrierTests: XCTestCase {
    func testClosedMitresAndHardwareFollowTheCollisionRails() throws {
        let track = Circuit(.hindmarsh)
        for site in [track,track.reversed()] {
            let lane = try XCTUnwrap(Lap(site,.electric).pitLane)
            for (rail,run) in zip(lane.rails,PitBarrier.panels(lane)) {
                XCTAssertEqual(run.faces.first?.a,rail.first)
                XCTAssertEqual(run.faces.last?.b,rail.last)
                XCTAssertGreaterThan(run.joints.count,20)
                var lengths = Array(repeating:Float.zero,count:run.joints.count+1)
                for face in run.faces {
                    lengths[face.module] += distance(face.a,face.b)
                    XCTAssertGreaterThan(distance(face.a,face.b),0.00001)
                    let n = left(normalize(face.b-face.a))
                    XCTAssertEqual(abs(dot(n,face.start)),1,accuracy:0.001)
                    XCTAssertEqual(abs(dot(n,face.end)),1,accuracy:0.001)
                }
                for l in lengths { XCTAssertEqual(l,1.6,accuracy:0.04) }
                for (p,q) in zip(run.faces,run.faces.dropFirst()) {
                    XCTAssertEqual(p.b,q.a)
                    XCTAssertEqual(p.end,q.start)
                    if p.module != q.module { XCTAssertEqual(run.joints[p.module].point,p.b) }
                }
            }
        }
    }
}
