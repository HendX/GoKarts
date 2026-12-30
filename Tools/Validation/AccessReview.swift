import AppKit
import simd
@testable import Apex
@testable import RacingCore

@main enum AccessReview {
    static func main() throws {
        let out = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
        func save(_ name:String,_ value:String) throws {
            try value.write(to:out.appendingPathComponent(name),atomically:true,encoding:.utf8)
        }
        var report = "site,reverse,kind,length_m,in_deg,out_deg,max_step_turn_deg,max_station_step_m,pit_intervals,swept_hits\n"
        for event in EventTrack.all {
            let terrain: TerrainGrid?
            switch event {
            case .layout: terrain = CircuitTerrainStore.bundledGrid(event.isMonarto ? .monarto : .bend)
            case .world(.nuriootpa): terrain = CircuitTerrainStore.bundledGrid(.nuriootpa)
            default: terrain = nil
            }
            for reverse in [false,true] where !reverse || event.allowsReverse {
                let track = event.circuit(reverse:reverse,terrain:terrain)
                let lap = Lap(track,event.recommended)
                guard let pit = lap.pitLane else {
                    report += "\(track.name),\(reverse),none,,,,,,,\n"
                    continue
                }
                // A split grid stores approach and departure in travel order.
                let swap = track.isReversed && pit.departure.isEmpty
                let path = swap ? Array(pit.path.reversed()) : pit.path
                let kind = track.venue == .hindmarsh ? "indoor" : event.isMonarto || !pit.departure.isEmpty || track.worldCircuit == .portElliot ? "local" : track.kartLayout == .bendGP || track.kartLayout == .bendSprint ? "partial" : "generated"
                func station(_ p:Section)->Float { pit.gridStation(p.point,track:track) }
                func angle(_ a:V,_ b:V)->Float { abs(atan2(dot(left(a),b),dot(a,b)))*180/Float.pi }
                let end = pit.departure.last ?? path.last!
                let start = station(path.first!), finish = station(end)
                let first = angle(path.first!.forward,track.section(start).forward*(swap ? -1 : 1))
                let last = angle(end.forward,track.section(finish).forward*(swap ? -1 : 1))
                var turn: Float = 0, step: Float = 0, run:Float = 0, hits = 0, visits = 0
                for segment in pit.branches {
                    var previous = false
                    for (a,b) in zip(segment,segment.dropFirst()) {
                        let heading = normalize(b.point-a.point)
                        run += distance(a.point,b.point)
                        turn = max(turn,angle(a.forward,b.forward))
                        step = max(step,abs(track.delta(station(a),station(b))))
                        let inside = pit.contains(b.point)
                        if inside && !previous { visits += 1 }
                        previous = inside
                        if lap.edges.hit(from:a.point,to:b.point,before:heading,after:heading,radius:0.68,halfLength:0.9,elevation:track.height(at:a.point,station:station(a))) != nil { hits += 1 }
                    }
                }
                report += "\(track.name),\(reverse),\(kind),\(run),\(first),\(last),\(turn),\(step),\(visits),\(hits)\n"
                guard kind=="local", let frame=track.siteFrame else { continue }
                let park = track.worldCircuit == .nuriootpa
                let port = track.worldCircuit == .portElliot
                let pooraka = track.worldCircuit == .pooraka
                let label = (park ? "park" : port ? "port" : pooraka ? "pooraka" : String(describing:track.kartLayout!))+(reverse ? "-back" : "")
                var trace = "road,x,y,width_m,station_m,height_m,limited\n"
                func point(_ p:V,_ type:String,_ w:Float,_ s:Float) {
                    let pixel = frame.origin+(frame.direction*p.x-left(frame.direction)*p.y)/frame.scale
                    trace += "\(type),\(pixel.x),\(pixel.y),\(w),\(s),\(track.height(at:p,station:s)),\(pit.contains(p))\n"
                }
                for i in track.road.indices {
                    let s = track.station(i)
                    point(track.road[i].point,"circuit",track.width(at:s),s)
                }
                for p in path { point(p.point,"access",pit.halfWidth*2,station(p)) }
                for p in pit.departure { point(p.point,"launch",pit.halfWidth*2,station(p)) }
                for (i,wall) in pit.rails.enumerated() {
                    for p in wall { point(p,"rail\(i)",0,0) }
                }
                try save(label+".csv",trace)
                if CommandLine.arguments.contains("--data") || reverse || !(park || port || pooraka || track.kartLayout == .monartoA) { continue }
                let course = Course(track:track,event.recommended,versus:event.recommended,previewOnly:true)
                func shot(_ key:String,_ pos:V,_ forward:V,_ height:Float,_ slope:Float) throws {
                    let pose = lap.pose(at:0)
                    let scene = Scene(course:course,pose:pose,camera:.driver,guide:false,compare:false,motion:Motion())
                    var view = scene.frame(16/9)
                    let f = normalize(ground(forward,slope)), r = normalize(cross(f,up))
                    view.eye = Q(ground(pos,track.height(at:pos)+height),key.contains("high") ? 1.5 : 1.16)
                    view.ahead = Q(f,0)
                    view.right = Q(r,16/9)
                    view.above = Q(normalize(cross(r,f)),view.above.w)
                    let bitmap = NSBitmapImageRep(cgImage:scene.preview(1280,720,from:view))
                    try bitmap.representation(using:.png,properties:[:])!.write(to:out.appendingPathComponent(label+"-"+key+".png"))
                }
                if pooraka {
                    // Match the submitted aerial's west-up view.
                    let west = left(frame.mapUp)
                    try shot("high",frame.point(V(293,649)),west,80,-120)
                    try shot("approach",path[0].point,path[0].forward,0.97,-0.055)
                    try shot("return",path[path.count/2].point,path[path.count/2].forward,0.97,-0.055)
                    try shot("launch",pit.departure[0].point,pit.departure[0].forward,0.97,-0.055)
                } else if port {
                    let n = frame.mapUp
                    for (name,f) in [("south",-n),("north",n),("west",left(n)),("east",-left(n))] {
                        try shot(name,frame.portElliotPoint(V(37,30)),f,0.96,-0.04)
                    }
                    for i in [0,105,205,310] {
                        let p = lap.pose(at:Float(i))
                        try shot("run-\(i)",p.point,p.forward,0.96,-0.06)
                    }
                } else {
                    for (name,position,heading,h) in park ?
                        [("high",V(260,1430),V(0,1),Float(69)),("in",V(401,1200),V(0.13,1),0.97),("out",V(196,1500),V(1,0.51),0.97)] :
                        [("high-in",V(469,518),V(0,1),Float(50)),("high-out",V(97,513),V(0,1),55),("in",V(498,456),V(-0.34,1),0.97),("out",V(105,572),V(-1,-0.59),0.97)] {
                        try shot(name,frame.point(position),normalize(frame.point(position+heading)-frame.point(position)),h,h>10 ? -80 : -0.055)
                    }
                }
            }
        }
        try save("access.csv",report)
    }
}
