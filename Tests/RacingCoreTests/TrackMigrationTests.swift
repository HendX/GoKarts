import XCTest
@testable import RacingCore
@testable import Apex

final class TrackMigrationTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Tracks/Venues")
    }

    func testRentalComponentsRequireValidLocalGeometry() throws {
        func load(_ id: String) throws -> TrackDocument {
            try TrackDocument.load(Data(contentsOf:root.appendingPathComponent(id+".json")))
        }
        var narrow = try load("oz-ekarts-holden-hill-indoor")
        narrow.site?.scenery?.warehouse?.offsetTurn = 0
        XCTAssertThrowsError(try narrow.validate())
        var staged = try load("power-kart-raceway-canberra")
        staged.site?.scenery?.warehouse?.stagingStation = 5000
        XCTAssertThrowsError(try staged.validate())
        var covered = try load("drift-city-onboard-study")
        covered.site?.scenery?.deck?.underpass = V(0.9,0.6)
        XCTAssertThrowsError(try covered.validate())
        var banked = try load("auscarts-port-melbourne")
        banked.site?.scenery?.warehouse?.bowl?.z = 0
        XCTAssertThrowsError(try banked.validate())
        var hybrid = try load("kartmania-gepps-cross")
        hybrid.site?.scenery?.grounds?.enclosure = .init(bounds:SIMD4(-50,0,-10,50),height:7,
                                                        doors:[V(-4,7),V(5,12)])
        XCTAssertThrowsError(try hybrid.validate())
    }

    func testFormulaFramesAndFacilityBoundaries() throws {
        var doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("adelaide.json")))
        for layout in doc.layouts {
            let track = try doc.comparisonCircuit(layout:layout.id,reverse:false)
            XCTAssertNil(track.grandPrix)
            XCTAssertTrue(track.isStreetCircuit)
            XCTAssertEqual(layout.infrastructure?.forward.grid.count,18)
            let reference = Circuit(grandPrix:try XCTUnwrap(GrandPrix(rawValue:layout.name)))
            for point in [V.zero,track.mapCenter,track.section(200).point] {
                XCTAssertEqual(track.adelaideDiagramPoint(point),reference.adelaideDiagramPoint(point))
            }
        }
        doc.layouts[0].infrastructure?.formula?.street?.forward = .zero
        XCTAssertThrowsError(try doc.validate())
        var coast = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("gulf-coast-raceway.json")))
        coast.layouts[0].infrastructure?.formula?.shore = nil
        XCTAssertThrowsError(try coast.validate())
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
            XCTAssertGreaterThanOrEqual(document.schemaVersion,5)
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

    func testInactivePavementAndBannerFollowTheOtherLayoutByID() throws {
        var doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("x-karts-evanston-south.json")))
        doc.layouts.reverse()
        let id = "x-karts-junior"
        for reverse in [false,true] {
            let track = try doc.comparisonCircuit(layout:id,reverse:reverse)
            XCTAssertNil(track.worldCircuit)
            XCTAssertEqual(track.unusedLayout?.id,"x-karts-adult")
            XCTAssertEqual(track.scenery?.grounds?.layoutBanners?[id],"X JUNIOR")
            XCTAssertEqual(track.scenery?.grounds?.paddock?.origins[id],V(126,0))
        }
        let clean = doc
        doc.site?.scenery?.grounds?.paddock?.bays = 0
        XCTAssertThrowsError(try doc.encoded())
        doc = clean
        doc.site?.scenery?.grounds?.layoutBanners = ["missing":"Bad key"]
        XCTAssertThrowsError(try doc.encoded())
        doc = clean
        doc.layouts.removeLast()
        XCTAssertThrowsError(try doc.encoded())
    }

    func testStandaloneGroundsAndWarehouseBoundaries() throws {
        func read(_ site: String) throws -> TrackDocument {
            try TrackDocument.load(Data(contentsOf:root.appendingPathComponent(site+".json")))
        }
        var hall = try read("moore-park")
        for layout in hall.layouts {
            let track = try hall.comparisonCircuit(layout:layout.id,reverse:false)
            XCTAssertNil(track.worldCircuit)
            XCTAssertTrue(track.closedWarehouse)
            XCTAssertFalse(track.hasPitStart)
        }
        var outdoor = try read("bahrain-international-karting-circuit")
        let id = outdoor.layouts[0].id
        let track = try outdoor.comparisonCircuit(layout:id,reverse:false)
        XCTAssertNil(track.worldCircuit)
        XCTAssertEqual(track.scenery?.grounds?.garage?.bays,10)
        outdoor.site?.scenery?.grounds?.garage?.bays = 0
        XCTAssertThrowsError(try outdoor.comparisonCircuit(layout:id,reverse:false))
        hall.site?.scenery?.warehouse?.depth = -1
        XCTAssertThrowsError(try hall.comparisonCircuit(layout:hall.layouts[0].id,reverse:false))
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
        let forward = try doc.comparisonCircuit(layout:id,reverse:false)
        let reverse = try doc.comparisonCircuit(layout:id,reverse:true)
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
        var track = try doc.comparisonCircuit(layout:doc.layouts[0].id,reverse:false)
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
        XCTAssertThrowsError(try doc.comparisonCircuit(layout:doc.layouts[0].id,reverse:false))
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
        let t = try doc.comparisonCircuit(layout:id,reverse:false)
        let reversed = try doc.comparisonCircuit(layout:id,reverse:true)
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

    func testSceneNeedsNoVenueLookupAndPreservesPaintedGrid() throws {
        for site in ["gravity-max-stratford","monarto","port-elliot-pits","p1-hindmarsh",
                     "gravity-max-wandsworth","teamsport-edmonton","teamsport-warrington"] {
            let doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent(site+".json")))
            for layout in doc.layouts {
                XCTAssertThrowsError(try doc.comparisonCircuit(layout:layout.id,reverse:false,context:.kart(.hindmarsh)))
                for reverse in [false,true] {
                    let circuit = try doc.comparisonCircuit(layout:layout.id,reverse:reverse)
                    XCTAssertNil(circuit.kartLayout)
                    XCTAssertNil(circuit.worldCircuit)
                    XCTAssertNil(circuit.deckRoute)
                    XCTAssertEqual(circuit.usesDeck,doc.site?.scenery?.deck != nil)
                    let data = try XCTUnwrap(layout.infrastructure)
                    let marks = reverse ? data.reverseGrid : data.forward.grid
                    XCTAssertEqual(marks.count,10)
                    XCTAssertEqual((0..<10).map(circuit.gridBox),marks)
                }
            }
        }
    }

    func testFixturesFollowLayoutAndDriveTheActualBoardAndLightGrid() throws {
        var doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("gravity-max-stratford.json")))
        let id = doc.layouts[0].id
        let other = doc.layouts[1].infrastructure?.fixtures
        let original = try XCTUnwrap(doc.layouts[0].infrastructure?.fixtures)
        XCTAssertNotEqual(original.lightGrid,other?.lightGrid)
        doc.layouts[0].infrastructure?.fixtures?.displayStation = 9
        doc.layouts[0].infrastructure?.fixtures?.lightGrid.x += 1
        doc.layouts[0].infrastructure?.fixtures?.span.x += 2
        let edited = try TrackDocument.load(doc.encoded())
        XCTAssertEqual(edited.layouts[1].infrastructure?.fixtures,other)
        for reverse in [false,true] {
            let track = try edited.comparisonCircuit(layout:id,reverse:reverse)
            let hall = IndoorVenue(Lap(track,.electric),mesh:Mesh())
            XCTAssertEqual(hall.span.x,original.span.x+2)
            XCTAssertEqual(hall.grid.grid.x,original.lightGrid.x+1)
            let screen = try XCTUnwrap(TrackTimingScreen(track:track))
            let section = track.section(9)
            XCTAssertEqual((screen.point-section.point).x*section.forward.x +
                           (screen.point-section.point).y*section.forward.y,0,accuracy:0.0001)
        }
        doc.layouts[0].infrastructure?.fixtures?.lights.x = 0.5
        XCTAssertThrowsError(try doc.encoded())
        doc.layouts[0].infrastructure?.fixtures = nil
        XCTAssertThrowsError(try doc.encoded())
    }

    func testPetrolClassSurvivesRemovalOfVenueIdentity() throws {
        var doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("teamsport-edmonton.json")))
        let track = try doc.comparisonCircuit(layout:doc.layouts[0].id,reverse:true)
        XCTAssertEqual(track.speedLimit(.four),45*0.44704)
        XCTAssertEqual(track.referenceMass(.four),195)
        XCTAssertNotEqual(track.power(.four,at:12),Vehicle.four.power(12))
        doc.layouts[0].session?.petrol = nil
        XCTAssertThrowsError(try doc.encoded())
    }

    func testHallPrintsAreResolvedAndValidated() throws {
        let data = try Data(contentsOf:root.appendingPathComponent("p1-hindmarsh.json"))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        var site = try XCTUnwrap(object["site"] as? [String:Any])
        var scene = try XCTUnwrap(site["scenery"] as? [String:Any])
        var finish = try XCTUnwrap(scene["finish"] as? [String:Any])
        var hall = try XCTUnwrap(finish["hall"] as? [String:Any])
        func read(_ prints: [Int]) throws -> TrackDocument {
            hall["prints"] = prints
            finish["hall"] = hall
            scene["finish"] = finish
            site["scenery"] = scene
            object["site"] = site
            return try TrackDocument.load(JSONSerialization.data(withJSONObject:object))
        }
        var prints = try XCTUnwrap(hall["prints"] as? [Int])
        XCTAssertThrowsError(try read(Array(prints.dropLast())))
        XCTAssertThrowsError(try read(prints+[8]))
        XCTAssertThrowsError(try read(Array(repeating:0,count:prints.count)))
        func walls(_ doc: TrackDocument) throws -> [Float] {
            let t = try doc.comparisonCircuit(layout:doc.layouts[0].id,reverse:false)
            let scene = Course(track:t,.electric,versus:.electric)
            return scene.roof.vertices.map { $0.color.w }.filter { (32..<64).contains($0) }
        }
        let original = try walls(read(prints))
        prints.swapAt(0,1)
        let edited = try walls(read(prints))
        XCTAssertNotEqual(original,edited)
        XCTAssertEqual(original.sorted(),edited.sorted())
    }

    func testSplitAccessTravelsIndependentlyAndStopFollowsTheReturn() throws {
        for world in [WorldCircuit.pooraka,.nuriootpa] {
            let name = world == .pooraka ? "pro-karts-pooraka" : "nuriootpa-robinson-park"
            let doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent(name+".json")))
            let id = doc.layouts[0].id
            for reverse in [false,true] {
                if world == .nuriootpa && reverse {
                    XCTAssertThrowsError(try doc.comparisonCircuit(layout:id,reverse:true))
                    continue
                }
                let t = try doc.comparisonCircuit(layout:id,reverse:reverse)
                let original = CircuitID.world(world).circuit(reverse:reverse,terrain:nil)
                XCTAssertNil(t.worldCircuit)
                XCTAssertEqual(t.width(at:0),original.width(at:0))
                XCTAssertEqual(t.tyreChains,original.tyreChains)
                let lane = CircuitPitLane(t), expected = CircuitPitLane(original)
                XCTAssertEqual(lane.branches.count,2)
                XCTAssertEqual(lane.branches,expected.branches)
                XCTAssertEqual(lane.rails,expected.rails)
                let end = try XCTUnwrap(lane.path.last)
                var edited = doc
                edited.layouts[0].infrastructure?.split?.stopOffset += 0.25
                let copy = try TrackDocument.load(edited.encoded()).comparisonCircuit(layout:id,reverse:reverse)
                let moved = CircuitPitLane(copy)
                XCTAssertEqual(moved.branches,lane.branches)
                XCTAssertEqual(moved.rails.count,1)
                for (a,b) in zip(lane.rails[0],moved.rails[0]) {
                    XCTAssertEqual((b.x-a.x)*end.forward.x + (b.y-a.y)*end.forward.y,0.25,accuracy:0.00002)
                }
                edited.layouts[0].infrastructure?.split?.halfWidth = 2
                let wider = CircuitPitLane(try edited.comparisonCircuit(layout:id,reverse:reverse))
                let span = wider.rails[0][0] - wider.rails[0][1]
                XCTAssertEqual(hypot(span.x,span.y),4,accuracy:0.00002)
                XCTAssertEqual(wider.branches,lane.branches)
            }
        }
    }

    func testSplitAccessRejectsIncompleteAndDegenerateFixtures() throws {
        let doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("nuriootpa-robinson-park.json")))
        var broken = doc
        broken.layouts[0].infrastructure?.split?.departure = [.zero,.zero]
        XCTAssertThrowsError(try broken.encoded())
        broken = doc
        broken.layouts[0].infrastructure?.split = nil
        XCTAssertThrowsError(try broken.encoded())
        broken = doc
        broken.site?.scenery?.park?.tyreWalls = []
        XCTAssertThrowsError(try broken.encoded())
        broken = doc
        broken.site?.scenery?.park = nil
        XCTAssertThrowsError(try broken.encoded())
        var yard = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent("pro-karts-pooraka.json")))
        yard.site?.scenery?.yard?.workshops = []
        XCTAssertThrowsError(try yard.encoded())
    }

    func testSharedRentalComplexUsesEachRoadFrameAndServiceLane() throws {
        let url = root.appendingPathComponent("the-bend-kartdrome.json")
        let doc = try TrackDocument.load(Data(contentsOf:url))
        XCTAssertEqual(doc.layouts.count,3)
        let layouts: [KartLayout] = [.bendGP,.bendSprint,.bendChallenge]
        for (i,layout) in doc.layouts.enumerated() {
            for reverse in [false,true] {
                let t = try doc.comparisonCircuit(layout:layout.id,reverse:reverse)
                let legacy = CircuitID.layout(layouts[i]).circuit(reverse:reverse,terrain:doc.site?.ground)
                XCTAssertNil(t.kartLayout)
                XCTAssertEqual(t.mapTint,legacy.mapTint)
                XCTAssertEqual(t.venueRoads,legacy.venueRoads)
                XCTAssertEqual(t.serviceLane,legacy.serviceLane)
                let lane = CircuitPitLane(t), old = CircuitPitLane(legacy)
                XCTAssertEqual(lane.branches,old.branches)
                XCTAssertEqual(lane.rails,old.rails)
                for section in lane.path {
                    XCTAssertEqual(t.height(at:section.point),legacy.height(at:section.point))
                }
            }
        }
        var copy = doc
        copy.layouts[1].infrastructure?.route?.tint = 0x123456
        let roundTrip = try TrackDocument.load(copy.encoded())
        XCTAssertEqual(roundTrip.site,doc.site)
        XCTAssertEqual(roundTrip.layouts[0],doc.layouts[0])
        XCTAssertEqual(roundTrip.layouts[2],doc.layouts[2])
        XCTAssertEqual(try roundTrip.comparisonCircuit(layout:doc.layouts[1].id,reverse:true).mapTint,0x123456)
        copy.layouts[1].infrastructure?.route?.closures = [.zero]
        XCTAssertThrowsError(try copy.encoded())
        copy = doc
        copy.site?.scenery?.complex?.shelterCount = 501
        XCTAssertThrowsError(try copy.encoded())
        copy.site?.scenery?.complex = nil
        XCTAssertThrowsError(try copy.encoded())
    }

    func testFictionalAuthoringExamplesCompileAndDrive() throws {
        let examples = root.deletingLastPathComponent().appendingPathComponent("Examples")
        let files = try FileManager.default.contentsOfDirectory(at:examples,includingPropertiesForKeys:nil)
            .filter { $0.pathExtension == "json" }
        XCTAssertTrue(Set(files.map(\.lastPathComponent)).isSuperset(of:["lantern.json","shed-four.json"]))
        for file in files {
            let doc = try TrackDocument.load(Data(contentsOf:file))
            XCTAssertEqual(try TrackDocument.load(doc.encoded()),doc)
            for layout in doc.layouts {
                let lap = Lap(try doc.compile(layout:layout.id),.electric)
                var race = SprintRace(lap,format:.laps(2),difficulty:.pro,seed:17,opponents:7)
                var player = Drive(lap)
                for _ in 0..<20000 {
                    race.advance(1/120)
                    race.resolveContacts(with:&player,playerActive:false)
                    if race.entrants.allSatisfy({ $0.finish != nil }) { break }
                }
                XCTAssertEqual(race.entrants.compactMap(\.finish).count,7,layout.id)
            }
        }
    }

    func testApronIsPaintOnlyAndCannotInventAPitOrReverseGrid() throws {
        for name in ["bibra-lake","joondalup","malaga","braybrook","campbellfield","moorabbin"] {
            var doc = try TrackDocument.load(Data(contentsOf:root.appendingPathComponent(name+".json")))
            let id = doc.layouts[0].id
            XCTAssertThrowsError(try doc.comparisonCircuit(layout:id,reverse:true))
            let t = try doc.comparisonCircuit(layout:id,reverse:false)
            XCTAssertTrue(t.hasCompactDeck)
            XCTAssertNil(t.deckRoute)
            XCTAssertNil(Lap(t,.electric).pitLane)
            XCTAssertNil(QualifyingPits(Lap(t,.electric)))
            let apron = try XCTUnwrap(t.compactDeck?.apron)
            doc.layouts[0].infrastructure?.compact?.apron.halfWidth += 0.25
            let copy = try TrackDocument.load(doc.encoded()).comparisonCircuit(layout:id,reverse:false)
            XCTAssertNotEqual(copy.compactDeck?.apron.corners,apron.corners)
            XCTAssertEqual(copy.road,t.road)
            XCTAssertEqual((0..<10).map(copy.gridBox),(0..<10).map(t.gridBox))
            doc.layouts[0].infrastructure?.compact?.apron.b = apron.a
            XCTAssertThrowsError(try doc.encoded())
            doc.layouts[0].infrastructure?.compact = nil
            XCTAssertThrowsError(try doc.encoded())
        }
    }

    func testBarrierBoundariesChangeSidesAndBuildingFixturesAreRequired() throws {
        func read(_ name: String) throws -> TrackDocument {
            try TrackDocument.load(Data(contentsOf:root.appendingPathComponent(name+".json")))
        }
        var hall = try read("p1-hindmarsh")
        hall.site?.scenery?.blocks?.gridEnd = 2
        for reverse in [false,true] {
            let track = try hall.comparisonCircuit(layout:hall.layouts[0].id,reverse:reverse)
            let side: Float = reverse ? 1 : -1
            XCTAssertTrue(track.usesBlock(V(1,0),side:side))
            XCTAssertFalse(track.usesBlock(V(2,0),side:side))
            XCTAssertFalse(track.usesBlock(V(1,0),side:-side))
        }
        hall.site?.scenery?.blocks = nil
        XCTAssertThrowsError(try hall.encoded())
        var coast = try read("port-elliot-pits")
        coast.site?.scenery?.frontage?.ridge = 1
        XCTAssertThrowsError(try coast.encoded())
        coast.site?.scenery?.frontage = nil
        XCTAssertThrowsError(try coast.encoded())
        var club = try read("monarto")
        club.site?.scenery?.tower?.shelterCount = 501
        XCTAssertThrowsError(try club.encoded())
        club.site?.scenery?.tower = nil
        XCTAssertThrowsError(try club.encoded())
    }
}
