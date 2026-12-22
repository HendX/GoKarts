import XCTest
import RacingCore
import simd
@testable import Apex

final class PaddockMeshTests: XCTestCase {
    func testClassSpecificPartsReachTheRacingBody() throws {
        let cache = KartShellCache()
        let classes: [(Vehicle,[Vertex]?)] = [
            (.two,PaddockMeshes.sprintEngine), (.four,PaddockMeshes.rentalEngine),
            (.rt8,PaddockMeshes.rentalEngine), (.rt8,PaddockMeshes.rt8Guard),
            (.electric,PaddockMeshes.electricDrive)
        ]
        for (vehicle,asset) in classes {
            let part = try XCTUnwrap(asset)
            let points = Set(cache.body(vehicle,paint:lime,braking:false,number:27).vertices.map(\.position))
            XCTAssertTrue(part.allSatisfy { points.contains($0.position) },vehicle.rawValue)
        }
        XCTAssertNotNil(PaddockMeshes.extinguisher)
        XCTAssertNotNil(PaddockMeshes.scissorLift)
        XCTAssertNil(PaddockMeshes.drive(for:.formula))
    }

    func testTyreKeepsTheBorePaintAndDimensionsInEitherOrientation() throws {
        let source = try XCTUnwrap(PaddockMeshes.barrierTyre)
        XCTAssertLessThanOrEqual(source.count / 3,576) // Previous individual barrier tyre.
        for axis in [up,along] {
            let mesh = Mesh()
            let center = P(2,3,0.6)
            mesh.barrierTyre(center,axle:axis,radius:0.49,halfWidth:0.12,paint:rgb(0xe0dfd5))
            XCTAssertEqual(mesh.vertices.count,source.count)
            var outer: Float = 0, halfWidth: Float = 0, bore: Float = 1
            for v in mesh.vertices {
                let delta = P(v.position.x,v.position.y,v.position.z)-center
                let z = dot(delta,axis), radius = length(delta-z*axis)
                outer = max(outer,radius)
                halfWidth = max(halfWidth,abs(z))
                bore = min(bore,radius)
                XCTAssertEqual(v.color.w,14)
                XCTAssertGreaterThan(v.color.x,0.3)
            }
            XCTAssertEqual(outer,0.49,accuracy:0.001)
            XCTAssertEqual(halfWidth,0.12,accuracy:0.001)
            XCTAssertEqual(bore,0.49*0.53,accuracy:0.001)
        }
    }
}
