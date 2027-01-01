import XCTest
@testable import Apex

final class IndexedMeshTests: XCTestCase {
    // One 13-byte vertex puts the following index data at an odd offset.
    private let fixture = Data(Array("AKM1".utf8) + [
        1,0,0,0, 3,0,0,0,
        0x10,0x27, 0xf0,0xd8, 0,0, 0,127,0, 255,128,0,64,
        0,0,0,0,0,0
    ])

    func testLittleEndianPackedVertex() throws {
        let mesh = try XCTUnwrap(IndexedMesh.decode(fixture))
        XCTAssertEqual(mesh.indices,[0,0,0])
        let point = try XCTUnwrap(mesh.vertices.first)
        XCTAssertEqual(point.position,SIMD4<Float>(1,-1,0,1))
        XCTAssertEqual(point.color,SIMD4<Float>(1,128.0/255,0,0))
        XCTAssertEqual(point.normal,SIMD4<Float>(0,1,0,64.0/255))
        XCTAssertEqual(BakedMesh.decode(fixture)?.count,3)
    }

    func testMalformedInputFailsBeforeUpload() {
        for end in 0..<fixture.count { XCTAssertNil(IndexedMesh.decode(fixture.prefix(end))) }
        for offset in [0,4,7,8,11,25,30] {
            var invalid = fixture
            invalid[offset] = 255
            XCTAssertNil(BakedMesh.decode(invalid))
        }
        XCTAssertNil(IndexedMesh.decode(fixture + Data([0])))
    }
}
