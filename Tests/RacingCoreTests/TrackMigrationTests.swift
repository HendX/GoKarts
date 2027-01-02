import XCTest
@testable import RacingCore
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

    func testInfrastructureDoesNotInheritTheReferenceGrid() throws {
        let bytes = try Data(contentsOf:root.appendingPathComponent("p1-hindmarsh.json"))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with:bytes) as? [String:Any])
        var layouts = try XCTUnwrap(object["layouts"] as? [[String:Any]])
        var data = try XCTUnwrap(layouts[0]["infrastructure"] as? [String:Any])
        var boxes = try XCTUnwrap(data["reverseGrid"] as? [[String:Any]])
        // A deliberately different box must reach only the reverse circuit.
        boxes[0]["lane"] = 0.875
        data["reverseGrid"] = boxes
        layouts[0]["infrastructure"] = data
        object["layouts"] = layouts
        let doc = try TrackDocument.load(JSONSerialization.data(withJSONObject:object))
        let id = doc.layouts[0].id
        let forward = try doc.comparisonCircuit(layout:id,reverse:false,context:.kart(.hindmarsh))
        let reverse = try doc.comparisonCircuit(layout:id,reverse:true,context:.kart(.hindmarsh))
        XCTAssertEqual(reverse.gridBox(0).lane,0.875)
        XCTAssertEqual(forward.gridBox(0),Circuit(.hindmarsh).gridBox(0))
        data["reverseGrid"] = Array(boxes.dropLast())
        layouts[0]["infrastructure"] = data
        object["layouts"] = layouts
        XCTAssertThrowsError(try TrackDocument.load(JSONSerialization.data(withJSONObject:object)))
    }

    func testSiteDataIsRequiredAndLandscapeCanExtendLocalTerrain() throws {
        let bytes = try Data(contentsOf:root.appendingPathComponent("monarto.json"))
        var doc = try TrackDocument.load(bytes)
        var track = try doc.comparisonCircuit(layout:doc.layouts[0].id,reverse:false,context:.layout(.monartoA))
        let field = try XCTUnwrap(TerrainGrid(side:3,spacing:20,heights:[0,0,0, 0,0,0, 0,0,12]))
        track.terrain = field
        var original = Circuit(kartLayout:.monartoA)
        original.terrain = field
        let corner = V(1680,-1680)
        XCTAssertEqual(track.height(at:corner),12)
        XCTAssertEqual(track.height(at:corner),original.height(at:corner))
        doc.site = .init(ground:nil,roads:[],serviceRoad:[])
        XCTAssertThrowsError(try doc.encoded())
        doc.layouts[0].infrastructure = nil
        XCTAssertThrowsError(try doc.comparisonCircuit(layout:doc.layouts[0].id,reverse:false,context:.layout(.monartoA)))
    }

    func testVenueRulesAndFixturesAreConsumedWithoutChangingTheControl() throws {
        let data = try Data(contentsOf:root.appendingPathComponent("p1-hindmarsh.json"))
        var source = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        var layouts = try XCTUnwrap(source["layouts"] as? [[String:Any]])
        var rules = try XCTUnwrap(layouts[0]["session"] as? [String:Any])
        rules["missedPlaces"] = 1
        rules["interval"] = 2.25
        rules["reversePitStart"] = false
        rules["electricLimit"] = 12
        rules["cornerReserve"] = 0.21
        layouts[0]["session"] = rules
        source["layouts"] = layouts

        var site = try XCTUnwrap(source["site"] as? [String:Any])
        var scenery = try XCTUnwrap(site["scenery"] as? [String:Any])
        var island = try XCTUnwrap(scenery["charging"] as? [String:Any])
        func edited(_ turns: [Int]) throws -> TrackDocument {
            island["signalTurns"] = turns
            scenery["charging"] = island
            site["scenery"] = scenery
            source["site"] = site
            return try TrackDocument.load(JSONSerialization.data(withJSONObject:source))
        }
        XCTAssertThrowsError(try edited([0]))
        XCTAssertThrowsError(try edited([99]))
        let doc = try edited([1])
        let id = doc.layouts[0].id
        let t = try doc.comparisonCircuit(layout:id,reverse:false,context:.kart(.hindmarsh))
        let reversed = try doc.comparisonCircuit(layout:id,reverse:true,context:.kart(.hindmarsh))
        let pits = try XCTUnwrap(QualifyingPits(Lap(t,.electric)))
        XCTAssertEqual(pits.missedReturnPlaces,1)
        XCTAssertEqual(pits.interval,2.25)
        XCTAssertNil(QualifyingPits(Lap(reversed,.electric)))
        XCTAssertEqual(t.speedLimit(.electric),12)
        XCTAssertEqual(t.rivalReserve,0.21)
        let control = Circuit(.hindmarsh)
        let original = Mesh(), editedMesh = Mesh()
        original.hindmarshSignals(control,running:true)
        editedMesh.hindmarshSignals(t,running:true)
        // One remaining corner signal and the island panel, down from six.
        XCTAssertGreaterThan(editedMesh.vertices.count,0)
        XCTAssertEqual(editedMesh.vertices.count*3,original.vertices.count)
        XCTAssertEqual(QualifyingPits(Lap(control,.electric))?.missedReturnPlaces,3)
    }

    func testInvalidDeckSpacingAndMissingDistrictFailClosed() throws {
        var outdoor = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("monarto.json")))
        outdoor.site?.scenery?.district = nil
        XCTAssertThrowsError(try outdoor.encoded())
        let bytes = try Data(contentsOf:root.appendingPathComponent("gravity-max-stratford.json"))
        let source = String(decoding:bytes,as:UTF8.self)
        let invalid = source.replacingOccurrences(of:"\"beamPitch\":8",with:"\"beamPitch\":0")
        XCTAssertThrowsError(try TrackDocument.load(Data(invalid.utf8)))
    }
}
