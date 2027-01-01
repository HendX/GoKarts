import simd
import SwiftUI
import RacingCore
@testable import Apex

/// Authoring and visual review use the same approved sites and map projection.
enum CatalogueExport {
    @discardableResult static func write(to root: URL) throws -> [VenueEntry] {
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        let entries = OfflineCircuits.catalogue
        let bytes = try encoder.encode(entries)
        try bytes.write(to:root.appendingPathComponent("venues.json"))
        print(entries.count,"venues",entries.flatMap(\.layouts).count,"layouts")
        // Quantised, display-only polylines. Simulation continues to use the source circuit.
        var maps = [String:[Int]]()
        for site in OfflineCircuits.library {
            let track = site.circuit(reverse:false,terrain:nil)
            let plan = CircuitMapPlan(track)
            let unit = 1000 / max(plan.span.x,plan.span.y)
            var coordinates = [Int]()
            for sample in 0..<192 {
                let point = track.section(track.length * Float(sample) / 192).point
                let offset = V(dot(point,-left(plan.north)),-dot(point,plan.north)) - plan.center
                coordinates.append(Int((offset.x * unit).rounded()))
                coordinates.append(Int((offset.y * unit).rounded()))
            }
            maps[site.name] = coordinates
        }
        encoder.outputFormatting = [.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(maps).write(to:root.appendingPathComponent("outlines.json"))
        return entries
    }
}

#if !AUTHOR_PACK
/// Runs on a Mac without opening a window. These are size fixtures for the
/// shared picker, never device screenshots or measurements of GPU performance.
@main struct ParityReview {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        let entries = try CatalogueExport.write(to:root)
        for track in [EventTrack.kart(.hindmarsh),.world(.moorePark)] {
            let prefix = track == .world(.moorePark) ? "layouts" : "picker"
            let menu = VenueMenu(entries,layout:track.name,choices:track == .world(.moorePark) ? [.state:"NSW"] : [:])
            let circuit = track.circuit(reverse:false,terrain:nil)
            for (w,h) in [(568,320),(852,393),(1000,700),(1194,834),(1920,1080)] {
                let inset: CGFloat = h < 490 ? 10 : 30
                let screen = VenueScreen(menu:menu,mode:"Time Trial",inset:inset,safe:EdgeInsets(),
                                         direct:w < 1800,previewCircuit:circuit,send:{ _ in })
                    .frame(width:CGFloat(w),height:CGFloat(h)).foregroundStyle(Color.racingCream)
                    .background(CircuitLivery(lowStripes:true)).environment(\.colorScheme,.dark)
                let image = ImageRenderer(content:screen).cgImage!
                let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
                try png.write(to:root.appendingPathComponent("\(prefix)-\(w).png"))
            }
        }
    }
}
#endif
