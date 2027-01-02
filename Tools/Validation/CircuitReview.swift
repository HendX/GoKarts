import AppKit
@testable import RacingCore
import simd
@testable import Apex

/// Extract the actual playable ribbons, including start-line seams. Declared
/// length is a construction input and cannot validate a traced shape by itself.
@main enum CircuitReview {
    static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        func save(_ name:String,_ value:String) throws {
            try value.write(to:root.appendingPathComponent(name),atomically:true,encoding:.utf8)
        }
        var rows = "name,reverse,target_m,chord_sum_m,max_step_ratio,closure_step_m,max_heading_step_deg,min_width_m,max_width_m,min_z_m,max_z_m,max_grade_pct,kerb_L_m,kerb_R_m,turns,pit_path_samples,line_m,planned_s,terrain_tile\n"
        var baseline = TrackBaseline()
        var aprons = "name,x,y\n"
        var sequences = "name,reverse,model_turns,apex_stations_m,model_radii_m\n"
        for event in EventTrack.all {
            let site: CircuitTerrainStore.Site?
            switch event {
            case .layout: site = event.isMonarto ? .monarto : .bend
            case .world(.nuriootpa): site = .nuriootpa
            default: site = event.hasTerrain ? .adelaide : nil
            }
            let terrain = site.flatMap { CircuitTerrainStore.bundledGrid($0) }
            for reverse in [false,true] {
                if reverse && !event.allowsReverse { continue }
                let t = event.circuit(reverse:reverse,terrain:terrain)
                // The game's coaching zones may split or combine a continuous bend.
                // Keep them in travel order, never infer an operator turn number.
                let zones = t.corners.sorted { $0.apex < $1.apex }
                let signs = zones.map { $0.sign > 0 ? "L" : "R" }.joined()
                let stations = zones.map { String(format:"%.2f",$0.apex) }.joined(separator:" ")
                let radii = zones.map { String(format:"%.2f",$0.radius) }.joined(separator:" ")
                sequences += "\"\(event.name)\",\(reverse),\(signs),\(stations),\(radii)\n"
                let faceColumns = t.worldCircuit == .ozEkarts
                var trace = "station,x,y,forward_x,forward_y,width,height,curvature,left,right"+(faceColumns ? ",left_clear_m,right_clear_m" : "")+"\n"
                var chords: Float = 0, maxStep: Float = 0, maxTurn: Float = 0, grade: Float = 0
                var low: Float = .infinity, high: Float = -.infinity
                var narrow: Float = .infinity, wide: Float = 0, l = 0, r = 0
                for (i,a) in t.road.enumerated() {
                    let j = t.index(i+1), b = t.road[j], s = t.station(i)
                    let ds = distance(a.point,b.point), width = t.width(at:s)
                    let z = t.height(at:a.point,station:s), dz = t.height(at:b.point,station:t.station(j))-z
                    let turn = atan2(dot(left(a.forward),b.forward),dot(a.forward,b.forward))
                    precondition(ds > 0 && ds.isFinite && z.isFinite && width > 0 && abs(length(a.forward)-1)<0.001,"Bad road at \(t.name) \(i)")
                    chords += ds
                    maxTurn = max(maxTurn,abs(turn))
                    maxStep = max(maxStep,ds)
                    low = min(low,z); high = max(high,z); grade = max(grade,abs(dz/ds))
                    narrow = min(narrow,width); wide = max(wide,width)
                    let kl = t.hasKerb(at:s,side:1), kr = t.hasKerb(at:s,side:-1)
                    if kl { l += 1 }
                    if kr { r += 1 }
                    if event.isVictorianPlan || event.isMoorePark || t.worldCircuit == .oxley || t.worldCircuit == .kingston || t.worldCircuit == .ozEkarts || t.worldCircuit == .powerKart || t.worldCircuit == .nuriootpa || t.deckRoute == .driftCity || t.deckRoute?.isPowerPlay == true {
                        var fields: [Float] = [s,a.point.x,a.point.y,a.forward.x,a.forward.y,width,z,turn/ds,kl ? 1 : 0,kr ? 1 : 0]
                        if faceColumns { fields += [t.barrierOffset(index:i,side:1),t.barrierOffset(index:i,side:-1)] }
                        trace += fields.map { String(format:"%.5f",$0) }.joined(separator:",")+"\n"
                    }
                }
                if t.worldCircuit == .ozEkarts, let frame = t.siteFrame {
                    try save("holden.csv",trace)
                    try save("holden-scale.txt",String(frame.scale))
                }
                if event.isVictorianPlan || event.isMoorePark, let frame = t.siteFrame {
                    let stem = event.name.replacingOccurrences(of:" · ",with:"-").replacingOccurrences(of:" ",with:"").lowercased()
                    try save(stem+".csv",trace)
                    try save(stem+"-scale.txt",String(frame.scale))
                }
                if t.worldCircuit == .oxley, let frame = t.siteFrame {
                    try save("oxley.csv",trace)
                    try save("oxley-scale.txt",String(frame.scale))
                }
                if t.worldCircuit == .kingston, let frame = t.siteFrame {
                    try save("kingston.csv",trace)
                    try save("kingston-scale.txt",String(frame.scale))
                }
                if (t.venue == .auscarts || t.worldCircuit == .oxley || t.worldCircuit == .kingston) && !reverse {
                    let city = t.worldCircuit == .oxley ? "Oxley" : t.worldCircuit == .kingston ? "Kingston" : "Melbourne"
                    let course = Course(track:t,.electric,versus:.electric,previewOnly:true)
                    for metres in (t.worldCircuit == .kingston ? [200,120,0] : [25,10,0]) {
                        let s = t.length-Float(metres)
                        var scene = Scene(course:course,pose:course.lap.pose(at:s),camera:.driver,guide:true,compare:false,motion:course.lap.motion(at:s))
                        for night in [false,true] {
                            scene.nightLighting = night
                            let bitmap = NSBitmapImageRep(cgImage:scene.preview(960,540))
                            let file = root.appendingPathComponent("\(city)-\(metres)-\(night).png")
                            try bitmap.representation(using:.png,properties:[:])!.write(to:file)
                        }
                    }
                }
                if t.worldCircuit == .powerKart, let frame = t.siteFrame {
                    try save("canberra.csv",trace)
                    let origin = frame.point(PowerKart.rectify(.zero))
                    let u = frame.point(PowerKart.rectify(V(1000,0)))-origin
                    let v = frame.point(PowerKart.rectify(V(0,1000)))-origin
                    try save("canberra-frame.csv","x,y\n\(origin.x),\(origin.y)\n\(u.x),\(u.y)\n\(v.x),\(v.y)\n")
                    let course = Course(track:t,.electric,versus:.electric,previewOnly:true)
                    for corner in t.corners where [1,4,5,6,7,9,15].contains(corner.number) {
                        for camera in [Camera.driver,.chase] {
                            let detail = (4...7).contains(corner.number)
                            let station = corner.apex-(detail ? 3 : 8)
                            var scene = Scene(course:course,pose:course.lap.pose(at:station),camera:camera,guide:false,compare:false,motion:course.lap.motion(at:station))
                            scene.nightLighting = detail
                            let bitmap = NSBitmapImageRep(cgImage:scene.preview(960,540))
                            let target = root.appendingPathComponent("ACT-\(corner.number)-\(camera.rawValue).png")
                            try bitmap.representation(using:.png,properties:[:])!.write(to:target)
                        }
                    }
                }
                if let apron = PitApron(t.deckRoute) {
                    try save(t.name+".csv",trace)
                    for point in apron.corners {
                        aprons += "\(t.name),\(point.x),\(point.y)\n"
                    }
                }
                if t.deckRoute == .driftCity { try save("drift-study.csv",trace) }
                let lap = Lap(t,event.recommended)
                baseline.record(lap,reverse:reverse)
                // The route summary counts samples, so a displaced loop
                // otherwise passes review whenever its point count is stable.
                if t.venue == .hindmarsh, let pit = lap.pitLane {
                    var data = "part,index,x_m,y_m,illustration_x_px,illustration_y_px\n"
                    func record(_ name:String,_ points:[V]) {
                        for (index,p) in points.enumerated() {
                            let q = P1Accuracy.plan(p)
                            data += "\(name),\(index),\(p.x),\(p.y),\(q.x),\(q.y)\n"
                        }
                    }
                    record("path",pit.path.map(\.point))
                    for (i,wall) in pit.rails.enumerated() { record("rail\(i)",wall) }
                    if reverse {
                        let forward = try String(contentsOf:root.appendingPathComponent("hindmarsh-pit.csv"),encoding:.utf8)
                        precondition(forward == data,"Reverse pit walls differ from forward geometry")
                    } else {
                        try save("hindmarsh-pit.csv",data)
                    }
                }
                precondition(lap.duration.isFinite && lap.duration > 0 && maxStep < t.step*1.1,"Check route \(t.name)")
                let seam = distance(t.road.first!.point,t.road.last!.point)
                let data: [Float] = [t.length,chords,maxStep/t.step,seam,maxTurn*180 / .pi,narrow,wide,low,high,grade*100,Float(l)*t.step,Float(r)*t.step]
                rows += "\"\(event.name)\",\(reverse)," + data.map{ String(format:"%.4f",$0) }.joined(separator:",")
                rows += ",\(t.corners.count),\(lap.pitLane?.branches.reduce(0) { $0+$1.count } ?? 0),\(lap.lineLength),\(lap.duration),\(terrain == nil ? "none" : site!.filename)\n"
                if t.worldCircuit == .nuriootpa {
                    try save("robinson.csv",trace)
                    var marks = "run,end,u_px,v_px,x_m,y_m\n"
                    guard let frame = t.siteFrame else { preconditionFailure("No aerial transform") }
                    for (i,strip) in RobinsonPark.kerbs.enumerated() {
                        for (label,uv) in [("entry",strip.entry),("exit",strip.exit)] {
                            let xy = frame.point(uv)
                            marks += "\(i+1),\(label),\(uv.x),\(uv.y),\(xy.x),\(xy.y)\n"
                        }
                    }
                    try save("observations.csv",marks)
                    let c = Course(track:t,.two,versus:.two,previewOnly:true)
                    for corner in t.corners {
                        for camera in [Camera.driver,.chase] {
                            let station = corner.apex-9
                            let scene = Scene(course:c,pose:c.lap.pose(at:station),camera:camera,guide:false,compare:false,motion:c.lap.motion(at:station))
                            let bitmap = NSBitmapImageRep(cgImage:scene.preview(960,540))
                            let target = root.appendingPathComponent("\(corner.code)-\(camera.rawValue).png")
                            try bitmap.representation(using:.png,properties:[:])!.write(to:target)
                        }
                    }
                }
            }
        }
        try save("pit-aprons.csv",aprons)
        try save("sequences.csv",sequences)
        try save("routes.csv",rows)
        // Audit non-catalogue fixtures without changing consumer admission or
        // the evidence protocol's Australian route export.
        let fixtures: [EventTrack] = [.kart(.indoor),.kart(.outdoor),.kart(.saltpan)]
            + GrandPrix.allCases.map(EventTrack.gp)
        for event in fixtures where !EventTrack.all.contains(event) {
            let terrain = event.hasTerrain ? CircuitTerrainStore.bundledGrid(.adelaide) : nil
            let track = event.circuit(reverse:false,terrain:terrain)
            baseline.record(Lap(track,event.recommended),reverse:false)
        }
        try save("baseline.csv",baseline.csv)
    }
}
