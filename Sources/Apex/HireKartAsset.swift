import Foundation

/// Baked by Tools/BakeHireKart.py from ScadBox's millimetre OBJ and MTL.
enum BakedMesh {
    static func load(_ name: String, directory: String? = nil) -> [Vertex]? {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        guard let url = bundle.url(forResource:name,withExtension:"mesh",subdirectory:directory),
              let data = try? Data(contentsOf:url,options:.mappedIfSafe) else { return nil }
        return decode(data)
    }

    static func decode(_ data: Data) -> [Vertex]? {
        guard let mesh = IndexedMesh.decode(data) else { return nil }
        return mesh.indices.map { mesh.vertices[Int($0)] }
    }
}

enum HireKartAsset {
    static let vertices = BakedMesh.load("HireKart")
    static let useOriginalForReview = CommandLine.arguments.contains("--port-elliot-kart-review")
                                   && CommandLine.arguments.contains("--original-body")
}
