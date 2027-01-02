import XCTest
import RacingCore
@testable import Apex

final class TrackMigrationTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Tracks/Venues")
    }

    func testEveryRouteHasAReproducibleDocumentAndNoImplicitFallback() throws {
        let files = try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)
            .filter { $0.pathExtension == "json" }
        var routes = Set<String>()
        let extras: [CircuitID] = [.kart(.indoor),.kart(.outdoor),.kart(.saltpan)] + GrandPrix.allCases.map(CircuitID.gp)
        let all = CircuitID.all + extras.filter { !CircuitID.all.contains($0) }
        let expected = Dictionary(uniqueKeysWithValues:all.map { ($0.name,$0) })
        for file in files {
            let bytes = try Data(contentsOf:file)
            let document = try TrackDocument.load(bytes)
            XCTAssertEqual(document.id,file.deletingPathExtension().lastPathComponent)
            XCTAssertEqual(try document.encoded(),bytes)
            for layout in document.layouts {
                let event = try XCTUnwrap(expected[layout.name])
                XCTAssertTrue(routes.insert(layout.name).inserted)
                let ribbon = try XCTUnwrap(layout.ribbon)
                XCTAssertEqual(ribbon.reversible,CircuitID.all.contains(event) && event.allowsReverse)
                XCTAssertThrowsError(try document.compile(layout:layout.id))
                XCTAssertThrowsError(try document.compileRoad(layout:"absent"))
                if !ribbon.reversible { XCTAssertThrowsError(try document.compileRoad(layout:layout.id,reverse:true)) }
                for reverse in ribbon.reversible ? [false,true] : [false] {
                    let road = try document.compileRoad(layout:layout.id,reverse:reverse)
                    let reference = event.circuit(reverse:reverse,terrain:nil)
                    XCTAssertEqual(road.bends,reference.corners)
                    XCTAssertEqual(road.sections.count,reference.count)
                    for (i,p) in road.sections.enumerated() {
                        let s = reference.road[i]
                        if p.point != s.point || p.forward != s.forward ||
                            p.across(road.cross[i].z) != reference.barrierPoint(index:i,side:1) ||
                            p.across(-road.cross[i].w) != reference.barrierPoint(index:i,side:-1) {
                            XCTFail("Road drift at \(layout.id), reverse \(reverse), sample \(i)")
                            break
                        }
                    }
                }
            }
        }
        XCTAssertEqual(routes,Set(expected.keys))
    }

    func testInspectionPreservesDirectionalLightingAndRejectsDamagedComponents() throws {
        let bytes = try Data(contentsOf:root.appendingPathComponent("p1-hindmarsh.json"))
        var doc = try TrackDocument.load(bytes)
        let original = doc.layouts
        doc.name = "Inspection copy"
        let reopened = try TrackDocument.load(doc.encoded())
        XCTAssertEqual(reopened.layouts,original)
        let id = doc.layouts[0].id
        XCTAssertNotEqual(try doc.compileRoad(layout:id).lights,try doc.compileRoad(layout:id,reverse:true).lights)
        let source = String(decoding:bytes,as:UTF8.self)
        for injection in ["\"cross\":[[0,0,0,0],", "\"cross\":[\"unknown\","] {
            let bad = source.replacingOccurrences(of:"\"cross\":[",with:injection)
            XCTAssertThrowsError(try TrackDocument.load(Data(bad.utf8)))
        }
        let unknown = source.replacingOccurrences(of:"\"lights\":",with:"\"futureFeature\":1,\"lights\":")
        XCTAssertThrowsError(try TrackDocument.load(Data(unknown.utf8)))
    }
}
