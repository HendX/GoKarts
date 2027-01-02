import Foundation
import RacingCore
import XCTest

final class TrackDocumentTests: XCTestCase {
    private func sample() throws -> Data {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try Data(contentsOf:root.appendingPathComponent("Tracks/dock-12.json"))
    }

    func testStandardMatchesLegacyAndBothLayoutsRoundTrip() throws {
        let draft = try TrackDocument.load(sample())
        let bytes = try draft.encoded()
        let copy = try TrackDocument.load(bytes)
        XCTAssertEqual(copy,draft)
        XCTAssertEqual(try copy.encoded(),bytes)
        let t = try copy.compile(layout:"standard"), old = Circuit(.indoor)
        XCTAssertEqual(t.length,old.length)
        XCTAssertEqual(t.width,old.width)
        XCTAssertEqual(t.road.count,old.road.count)
        XCTAssertEqual(t.corners.map(\.apex),old.corners.map(\.apex))
        for (i,s) in t.road.enumerated() {
            XCTAssertEqual(s.point,old.road[i].point)
            XCTAssertEqual(s.forward,old.road[i].forward)
            for side: Float in [-1,1] {
                XCTAssertEqual(t.barrierPoint(index:i,side:side),old.barrierPoint(index:i,side:side))
            }
        }
        let lap = Lap(t,.electric), baseline = Lap(old,.electric)
        XCTAssertEqual(lap.times,baseline.times)
        XCTAssertEqual(lap.samples.map(\.point),baseline.samples.map(\.point))
        let club = try copy.compile(layout:"club")
        XCTAssertEqual(club.corners.count,4)
        XCTAssertNotEqual(club.length,t.length)
    }

    func testDraftEditsAreIsolated() throws {
        let original = try TrackDocument.load(sample())
        var draft = original
        draft.layouts[0].turns[1].radius += 1
        XCTAssertNotEqual(try draft.compile(layout:"standard").length,Circuit(.indoor).length)
        XCTAssertEqual(try draft.compile(layout:"club").length,try original.compile(layout:"club").length)
        XCTAssertEqual(try TrackDocument.load(draft.encoded()),draft)
    }

    func testRejectInvalidDraftsBeforeSampling() throws {
        let source = try sample()
        let text = String(decoding:source,as:UTF8.self)
        for (old,new) in [("indoor.fillet.v1","missing"),("metres","yards"),("fictional","verified"),
                          ("\"schemaVersion\": 1","\"schemaVersion\": 2"),("\"club\"","\"standard\""),
                          ("\"gantry\"","\"bay\""),("\"bay\"","\"../bay\""),
                          ("\"radius\":10","\"radius\":1"),("\"radius\":12","\"radius\":20"),
                          ("\"y\":0","\"y\":1"),("\"x\":47","\"x\":47,\"unknown\":true")] {
            let bad = Data(text.replacingOccurrences(of:old,with:new).utf8)
            XCTAssertNotEqual(bad,source)
            XCTAssertThrowsError(try TrackDocument.load(bad))
        }
        XCTAssertThrowsError(try TrackDocument.load(Data(repeating:32,count:TrackDocument.maximumBytes+1)))
        var draft = try TrackDocument.load(source)
        XCTAssertThrowsError(try draft.compile(layout:"missing"))
        draft.layouts[0].turns[0].radius = .infinity
        XCTAssertThrowsError(try draft.encoded())
        draft.layouts[0].turns.removeAll()
        XCTAssertThrowsError(try draft.compile(layout:"standard"))
    }

    func testFlatCrossingCannotCompile() throws {
        var draft = try TrackDocument.load(sample())
        draft.layouts[1].turns[1].x = -52
        draft.layouts[1].turns[2].x = 47
        for i in 0..<4 { draft.layouts[1].turns[i].radius = 4 }
        XCTAssertThrowsError(try draft.compile(layout:"club")) { error in
            XCTAssertTrue(String(describing:error).contains("road overlap"),"\(error)")
        }
    }
}
