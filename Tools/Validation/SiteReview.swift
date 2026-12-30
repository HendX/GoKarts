import AppKit
import simd
@testable import Apex
@testable import RacingCore

/// Revisit the same paddock from every active route. Coordinates are in
/// master drawing units. Clearances and the geometry counts are model values.
@main enum SiteReview {
    static func main() throws {
        let folder = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var report = "layout,reverse,metres_per_plan_unit,pit_length_m,building_axis_to_pit_edge_m,road_to_axis_m,former_post_m,local_vertices\n"
        for layout in KartLayout.allCases {
            let monarto = layout.venue == .monarto
            let terrain = CircuitTerrainStore.bundledGrid(monarto ? .monarto : .bend)
            for reverse in (monarto ? [false,true] : [false]) {
                let track = EventTrack.layout(layout).circuit(reverse:reverse,terrain:terrain)
                let frame = track.siteFrame!
                let pit = layout.pitRoad.map(frame.point)
                let run = zip(pit,pit.dropFirst()).reduce(Float(0)){ $0+distance($1.0,$1.1) }
                let venue = Mesh()
                venue.kartSite(track)
                let name = layout.rawValue.replacingOccurrences(of:" ",with:"-")
                let anchor = frame.point(V(283,545))
                let axis = normalize(frame.point(V(284,545))-anchor)
                let across = -left(axis)
                var minPit: Float = .infinity
                var minRoad: Float = .infinity
                var oldPost: Float = .infinity
                if monarto {
                    for y: Float in [-4,0,4] {
                        let post = anchor+axis*y+across*2.2
                        for (a,b) in zip(pit,pit.dropFirst()) {
                            let q = a+clamp(dot(post-a,b-a)/length_squared(b-a))*(b-a)
                            oldPost = min(oldPost,distance(post,q)-layout.pitHalfWidth)
                        }
                    }
                    for i in -50...50 {
                        let c = anchor+axis*(Float(i)/10)
                        for (a,b) in zip(pit,pit.dropFirst()) {
                            let q = a+clamp(dot(c-a,b-a)/length_squared(b-a))*(b-a)
                            minPit = min(minPit,distance(c,q)-layout.pitHalfWidth)
                        }
                        for r in track.road { minRoad = min(minRoad,distance(c,r.point)) }
                    }
                }
                let gaps = monarto ? "\(minPit),\(minRoad),\(oldPost)" : ",,"
                report += "\(name),\(reverse),\(frame.scale),\(run),\(gaps),\(venue.vertices.count)\n"
                guard (layout == .monartoA && !reverse) || (layout == .monartoD && reverse) else { continue }
                let course = Course(track:track,.two,versus:.two,previewOnly:true)
                let aim = ground(anchor,track.height(at:anchor,station:0)+2.15)
                for (label,station) in [("run",-28),("grid",-9),("tower",-12),("pit",14)] {
                    let scene = Scene(course:course,pose:course.lap.pose(at:Float(station)),camera:.driver,
                                      guide:false,compare:false,motion:Motion())
                    var view = scene.frame(16/9)
                    if label == "tower" || label == "pit" {
                        let offset = label == "pit" ? across*13-axis*11 : axis*10-across*15
                        let eye = aim+ground(offset,label == "pit" ? 3.9 : -0.8)
                        let f = normalize(aim-eye), r = normalize(cross(f,up))
                        view.eye = Q(eye,2.85)
                        view.ahead = Q(f,0)
                        view.right = Q(r,16/9)
                        view.above = Q(normalize(cross(r,f)),view.above.w)
                    }
                    let bitmap = NSBitmapImageRep(cgImage:scene.preview(1280,720,from:view))
                    try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("\(name)-\(label).png"))
                }
            }
        }
        try report.write(to:folder.appendingPathComponent("layout.csv"),atomically:true,encoding:.utf8)
        print(report)
    }
}
