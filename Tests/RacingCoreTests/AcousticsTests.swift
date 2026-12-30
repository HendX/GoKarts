import RacingCore
import XCTest
import simd
@testable import Apex

final class AcousticsTests: XCTestCase {
    func testHallSizeDirectionAndDecay() throws {
        let p1 = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        let dock = Course(track:Circuit(.indoor),.electric,versus:.electric,previewOnly:true)
        let small = try XCTUnwrap(p1.acoustics), large = try XCTUnwrap(dock.acoustics)
        XCTAssertGreaterThan(large.decaySeconds,small.decaySeconds)
        var pose = dock.lap.pose(at:0)
        let a = large.returns(at:pose)
        pose.forward = -pose.forward
        XCTAssertEqual(a.samples.x,large.returns(at:pose).samples.y,accuracy:0.01)
        func measure(_ hall: HallAcoustics) -> Float {
            var late = DiffuseReturn(), first: Float = 0, tail: Float = 0, final: Float = 0
            var channels = V.zero
            for i in 0..<160000 {
                let frame = late.sample(i == 0 ? 1 : 0,feedback:hall.feedback)
                if i < 1493 && frame != .zero { XCTFail("Non-causal return"); break }
                channels += frame*frame
                if i < 12000 { first += length_squared(frame) }
                if (24000..<48000).contains(i) { tail += length_squared(frame) }
                if i > 144000 { final += length_squared(frame) }
            }
            XCTAssertGreaterThan(first,0.1)
            XCTAssertGreaterThan(tail,0.000001)
            XCTAssertLessThan(tail,0.1*first)
            XCTAssertLessThan(final,1e-6)
            XCTAssertEqual(channels.x/channels.y,1,accuracy:0.12)
            return tail
        }
        XCTAssertGreaterThan(measure(large),measure(small))
    }
}
