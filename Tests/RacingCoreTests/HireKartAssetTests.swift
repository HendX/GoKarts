import XCTest
import simd
@testable import Apex

final class HireKartAssetTests: XCTestCase {
    func testPackagedBodyFitsTheKartAndKeepsItsFinishes() throws {
        let vertices = try XCTUnwrap(HireKartAsset.vertices)
        var low = P(repeating:.infinity), high = P(repeating:-.infinity)
        var colours = Set<P>(), finishes = Set<Float>()
        for v in vertices {
            let p = P(v.position.x,v.position.y,v.position.z)
            low = simd_min(low,p); high = simd_max(high,p)
            colours.insert(P(v.color.x,v.color.y,v.color.z))
            finishes.insert(v.normal.w)
            let n = P(v.normal.x,v.normal.y,v.normal.z)
            XCTAssertEqual(length(n),1,accuracy:0.008)
        }
        // Local metres, positive Y at the nose, ground plane at zero.
        XCTAssertEqual(high.x-low.x,1.340,accuracy:0.002)
        XCTAssertEqual(high.y,0.930,accuracy:0.002)
        XCTAssertEqual(low.z,0.080,accuracy:0.002)
        XCTAssertEqual(high.z,0.766,accuracy:0.002)
        XCTAssertEqual(colours.count,5)
        XCTAssertGreaterThan(finishes.count,1)
        let historic = KartShellCache(portElliot:true).body(.four,paint:.zero,braking:false,number:27)
        XCTAssertEqual(Array(historic.vertices.prefix(3)).map(\.position),Array(vertices.prefix(3)).map(\.position))
        let regular = KartShellCache().body(.four,paint:.zero,braking:false,number:27)
        XCTAssertNotEqual(regular.vertices.count,historic.vertices.count)
    }
}
