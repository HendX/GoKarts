import AppKit
import simd
@testable import Apex
@testable import RacingCore

/// Compare the shared approaches in both directions from fixed route stations.
/// All distances are from the model, without assigning speed to the reference video.
@main enum MonartoReview {
    static func main() throws {
        let dir = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        var runs = "layout,anticlockwise,side,start_m,end_m,length_m\n"
        for layout in Venue.monarto.kartLayouts {
            for reverse in [false,true] {
                let t = EventTrack.layout(layout).circuit(reverse:reverse,terrain:CircuitTerrainStore.bundledGrid(.monarto))
                let name = String(describing:layout)
                for side: Float in [-1,1] {
                    var start: Int?
                    for i in 0...t.count {
                        let active = i < t.count && t.hasKerb(at:t.station(i),side:side)
                        if active && start == nil { start = i }
                        if !active, let first = start {
                            let a = Float(first)*t.step, b = Float(i)*t.step
                            runs += "\(name),\(reverse),\(side),\(a),\(b),\(b-a)\n"
                            start = nil
                        }
                    }
                }
                let course = Course(track:t,.two,versus:.two,previewOnly:true)
                let views = ["Infield hook","Inner hairpin","Paddock elbow","North link",
                             "Diagonal","Diagonal exit","Cross circuit"]
                for turn in t.corners where views.contains(turn.name) {
                    let camera = turn.name == "Inner hairpin" ? turn.end-13 : turn.apex-12
                    let pose = course.lap.pose(at:reverse && turn.name == "Inner hairpin" ? turn.start-8 : camera)
                    let scene = Scene(course:course,pose:pose,camera:.driver,guide:false,compare:false,motion:Motion())
                    let image = NSBitmapImageRep(cgImage:scene.preview(960,540))
                    let file = name+(reverse ? "-ccw-" : "-cw-")+turn.name.replacingOccurrences(of:" ",with:"-")+".png"
                    try image.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(file))
                }
            }
        }
        try runs.write(to:dir.appendingPathComponent("strips.csv"),atomically:true,encoding:.utf8)
    }
}
