// Inspect the actual software/Metal atlas and baked triangles. A batch hash
// alone doesn't say which material, placement or atlas slice drifted.
import Foundation
@testable import Apex
@testable import RacingCore

enum TrackMaterials {
    static func atlasManifest() throws -> String {
        guard let atlas = SurfaceAtlas.shared, atlas.levels.count == 9,
              SurfaceAtlas.layerCount == 40 else { throw TrackDocument.Issue("Missing surface or print atlas") }
        var rows = "layer,mip,rgba_sha256\n"
        for (level,bytes) in atlas.levels.enumerated() {
            let side = SurfaceAtlas.side >> level, size = 4*side*side
            guard bytes.count == SurfaceAtlas.layerCount*size else { throw TrackDocument.Issue("Incomplete atlas") }
            for layer in 0..<SurfaceAtlas.layerCount {
                let start = layer*size
                rows += "\(layer),\(level),\(signature(Array(bytes[start..<start+size])))\n"
            }
        }
        return rows
    }

    static func manifest(_ course: Course) throws -> String {
        var rows = "batch,kind,code,first,vertices,sha256\n"
        for (name,mesh) in batches(course) {
            let vertices = mesh.vertices
            var materials = [UInt32:[Vertex]]()
            for v in vertices { materials[v.color.w.bitPattern,default:[]].append(v) }
            for code in materials.keys.sorted() {
                let group = materials[code]!
                rows += "\(name),material,\(String(code,radix:16)),,\(group.count),\(signature(group))\n"
            }
            var i = 0
            while i < vertices.count {
                let kind = vertices[i].color.w
                guard kind >= 32 && kind < 96 else { i += 1; continue }
                // Mesh.emuPrint emits four successive quads with half-float UVs.
                // Preserve placement, winding, tint and normals in each digest.
                let base = Int(kind)
                guard base.isMultiple(of:4), i+24 <= vertices.count,
                      (0..<24).allSatisfy({ vertices[i+$0].color.w == Float(base+$0/6) }) else {
                    throw TrackDocument.Issue("Malformed print at \(name) vertex \(i)")
                }
                let asset = base % 32 / 4
                let digest = signature(Array(vertices[i..<i+24]))
                rows += "\(name),\(base < 64 ? "mural" : "sticker"),\(asset),\(i),24,\(digest)\n"
                i += 24
            }
        }
        return rows
    }
}
