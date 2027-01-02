import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Version 1 edits tangent intersections. Version 2 imports sampled components.
/// Version 3 adds physical infrastructure. Version 4 adds scenery and race inputs.
public struct TrackDocument: Codable, Equatable, Sendable {
    public struct Turn: Codable, Equatable, Sendable {
        public let id: String
        public var name: String
        public var x, y, radius: Float
        var point: V { V(x,y) }
    }

    public struct Layout: Codable, Equatable, Sendable {
        public let id: String
        public var name: String
        public var width: Float
        public var turns: [Turn]
        public var ribbon: Ribbon?
        public var infrastructure: Infrastructure?
        public var session: SessionRules?
    }

    public struct Issue: Error, CustomStringConvertible {
        public let description: String
        init(_ message: String) { description = message }
    }

    public let schemaVersion: Int
    public var contentVersion: Int
    public let id, profile, units, provenance: String
    public var name: String
    public var layouts: [Layout]
    public var site: Site?
    public static let maximumBytes = 4194304

    public static func load(_ data: Data) throws -> Self {
        guard data.count <= maximumBytes else { throw Issue("Document exceeds 4 MiB") }
        let document = try JSONDecoder().decode(Self.self,from:data)
        // Codable normally ignores unknown keys. A draft editor must not erase
        // a property it cannot round-trip when the user saves an edit.
        let source = try JSONSerialization.jsonObject(with:data)
        let known = try JSONSerialization.jsonObject(with:JSONEncoder().encode(document))
        try checkKeys(source,known,path:"track")
        if document.schemaVersion == 1 && data.count > 131072 { throw Issue("Draft exceeds 128 KiB") }
        try document.validate()
        return document
    }

    private static func checkKeys(_ source: Any, _ known: Any, path: String) throws {
        if let input = source as? [String:Any], let fields = known as? [String:Any] {
            for (key,value) in input {
                guard let field = fields[key] else { throw Issue("Unsupported field \(path).\(key)") }
                try checkKeys(value,field,path:path+"."+key)
            }
        } else if let input = source as? [Any], let values = known as? [Any] {
            guard values.count == input.count else { throw Issue("Unexpected array length at \(path)") }
            for i in input.indices { try checkKeys(input[i],values[i],path:"\(path)[\(i)]") }
        }
    }

    public func encoded() throws -> Data {
        try validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys,.withoutEscapingSlashes]
        if schemaVersion == 1 { encoder.outputFormatting.insert(.prettyPrinted) }
        let data = try encoder.encode(self)
        guard data.count <= (schemaVersion == 1 ? 131072 : Self.maximumBytes) else { throw Issue("Encoded document exceeds profile size limit") }
        return data
    }

    func validate() throws {
        let draft = schemaVersion == 1 && profile == "indoor.fillet.v1" && provenance == "fictional"
        let standalone = (5...13).contains(schemaVersion) && profile == "scene.v\(schemaVersion)"
        let outdoor = site?.scenery?.grounds != nil, indoor = site?.scenery?.warehouse != nil
        let grounds = site?.scenery?.grounds
        let extended = grounds?.layoutBanners != nil || grounds?.mountains != nil || grounds?.edging != nil || grounds?.windmillTurn != nil || site?.scenery?.warehouse?.fitout != nil
        let warehouse = site?.scenery?.warehouse
        let covered = site?.scenery?.deck?.underpass != nil
        let special = [warehouse?.offsetTurn != nil,warehouse?.stagingStation != nil,warehouse?.bowl != nil,
                       grounds?.enclosure != nil,covered].filter { $0 }.count
        guard special == (schemaVersion == 12 ? 1 : 0),
              schemaVersion != 12 || (warehouse == nil || warehouse?.closed == true && warehouse?.fitout == nil),
              !extended || schemaVersion >= 11, !(outdoor && indoor), (schemaVersion >= 10) == (outdoor || indoor || covered),
              schemaVersion < 10 || (site?.scenery?.yard == nil && site?.scenery?.park == nil &&
                  site?.scenery?.paddock == nil && layouts.allSatisfy({ $0.infrastructure?.compact == nil }))
        else { throw Issue("Incompatible site components") }
        guard (schemaVersion == 9) == (site?.scenery?.complex != nil),
              layouts.allSatisfy({ ($0.infrastructure?.route != nil) == (schemaVersion == 9) })
        else { throw Issue("Incompatible shared complex or route markings") }
        guard schemaVersion != 8 || layouts.allSatisfy({ $0.infrastructure?.split != nil }) else { throw Issue("Missing split pit branches") }
        guard schemaVersion >= 8 || (site?.scenery?.yard == nil && site?.scenery?.park == nil &&
              layouts.allSatisfy({ $0.infrastructure?.split == nil })) else { throw Issue("Unexpected split access") }
        guard schemaVersion >= 7 || (layouts.allSatisfy({ $0.infrastructure?.compact == nil }) &&
              site?.scenery?.blocks == nil && site?.scenery?.tower == nil && site?.scenery?.frontage == nil)
        else { throw Issue("Incompatible placement profile") }
        guard standalone || layouts.allSatisfy({ $0.infrastructure?.fixtures == nil }) else { throw Issue("Incompatible fixture version") }
        let features = standalone || (schemaVersion == 4 && profile == "venue.v4")
        guard standalone == (site?.scenery?.finish != nil) else { throw Issue("Incompatible scene profile") }
        let physical = features || (schemaVersion == 3 && profile == "infrastructure.v3")
        guard features == (site?.scenery != nil), layouts.allSatisfy({ ($0.session != nil) == features })
        else { throw Issue("Incompatible scenery or session version") }
        if let scenery = site?.scenery {
            try checkDistrict(scenery)
            if let yard = scenery.paddock {
                guard Set(yard.closures.keys) == Set(layouts.map(\.id)), !yard.pads.isEmpty,
                      yard.sheds.allSatisfy({ $0.length > 0 && $0.width > 0 && $0.height > 0 })
                else { throw Issue("Invalid paddock or missing layout closures") }
            }
        }
        let sampled = ((schemaVersion == 2 && profile == "sampled.v2") || physical) && provenance == "legacy-model"
        guard physical == (site != nil), layouts.allSatisfy({ ($0.infrastructure != nil) == physical }) else {
            throw Issue("Incompatible infrastructure version")
        }
        guard (draft || sampled), units == "metres", (1...2147483647).contains(contentVersion) else {
            throw Issue("Unsupported track version, profile, units or provenance")
        }
        try Self.identity(id,name)
        guard (1...8).contains(layouts.count), Set(layouts.map(\.id)).count == layouts.count else {
            throw Issue("Provide 1–8 uniquely identified layouts")
        }
        for layout in layouts {
            if sampled {
                try Self.identity(layout.id,layout.name)
                guard let ribbon = layout.ribbon, layout.turns.isEmpty, (1...100).contains(layout.width) else {
                    throw Issue("Expected sampled geometry")
                }
                try ribbon.validate()
                if physical { try checkInfrastructure(layout,ribbon) }
                if let scenery = site?.scenery, let rules = layout.session {
                    guard (scenery.paddock != nil) == ribbon.rotateReverseFrame,
                          (scenery.neighbourhood != nil) == (ribbon.environment == "Outdoor" && !ribbon.rotateReverseFrame && layout.infrastructure?.split == nil && scenery.complex == nil && !outdoor)
                    else { throw Issue("Missing or incompatible neighbourhood") }
                    if standalone { try checkFinish(scenery,ribbon,layout.infrastructure?.fixtures) }
                    try checkFeatures(scenery,rules,ribbon)
                }
            } else {
                guard layout.ribbon == nil else { throw Issue("Unexpected sampled geometry") }
                try Self.validate(layout)
            }
        }
    }

    private static func identity(_ id: String,_ name: String) throws {
        let allowed = "abcdefghijklmnopqrstuvwxyz0123456789-"
        guard (1...48).contains(id.utf8.count), id.allSatisfy({ allowed.contains($0) }),
              !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              name.unicodeScalars.count <= 80, name.rangeOfCharacter(from:.controlCharacters) == nil else {
            throw Issue("Invalid identifier or display name at \(id.prefix(48))")
        }
    }

    private static func validate(_ layout: Layout) throws {
        let turns = layout.turns, n = turns.count
        try identity(layout.id,layout.name)
        guard (4...64).contains(n), (4...12).contains(layout.width),
              Set(turns.map(\.id)).count == n else {
            throw Issue("\(layout.id) needs 4–64 unique turns and a width of 4–12 m")
        }
        var cuts = [Float](), perimeter: Float = 0
        for (i,turn) in turns.enumerated() {
            try identity(turn.id,turn.name)
            let incoming = turn.point - turns[(i+n-1)%n].point
            let outgoing = turns[(i+1)%n].point - turn.point
            guard abs(turn.x) <= 500, abs(turn.y) <= 500, turn.radius > layout.width/2,
                  turn.radius <= 200, length(incoming) >= 1, length(outgoing) >= 1 else {
                throw Issue("\(layout.id)/\(turn.id) invalid position, edge length or inside radius")
            }
            let angle = acos(clamp(dot(planarUnit(incoming),planarUnit(outgoing)),-1,1))
            guard angle > 0.01, angle < Float.pi-0.01 else {
                throw Issue("\(turn.id) has a straight or reversing corner")
            }
            cuts.append(turn.radius*tan(angle/2))
            perimeter += length(incoming)
        }
        guard (60...1600).contains(perimeter) else { throw Issue("\(layout.id) tangent perimeter outside 60–1600 m") }
        // Circuit currently starts its first line at zero and closes there.
        // Both tangent cuts must leave space on that straight for the beam.
        guard turns[0].y == 0, turns[n-1].y == 0,
              turns[0].x > cuts[0]+1, -turns[n-1].x > cuts[n-1]+1 else {
            throw Issue("\(layout.id) must cross (0,0) heading +X on its closing straight")
        }
        for i in 1..<n where distance(turns[i].point,turns[i-1].point) < cuts[i]+cuts[i-1]+0.05 {
            throw Issue("Tangent cuts overlap between \(turns[i-1].id) and \(turns[i].id)")
        }
    }

    /// Validate again after edits. Only this path may turn a draft into a
    /// runtime course. Never dispatch by a real venue name supplied in JSON.
    public func compile(layout id: String) throws -> Circuit {
        try validate()
        guard schemaVersion == 1 else { throw Issue("Sampled roads require remaining venue components") }
        guard let layout = layouts.first(where: { $0.id == id }) else { throw Issue("Unknown layout \(id)") }
        let circuit = Circuit(studio:layout)
        // Bounded sampled corridor check, valid only for this flat profile.
        let gap = Int(ceil(2*layout.width/circuit.step))
        for i in circuit.road.indices {
            let end = min(circuit.count,circuit.count+i-gap+1)
            guard i+gap < end else { continue }
            for j in i+gap..<end where distance(circuit.road[i].point,circuit.road[j].point) < layout.width {
                throw Issue("\(id) road overlap near stations \(Int(circuit.station(i))) and \(Int(circuit.station(j))) m")
            }
        }
        return circuit
    }
}
