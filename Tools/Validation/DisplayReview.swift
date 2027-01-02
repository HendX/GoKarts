import AppKit
import simd
@testable import Apex
@testable import RacingCore

// Hold camera and car fixed while the real cached board, start panels and
// renderer uniforms change. Never substitute the extracted emitter payload.
@main enum DisplayReview {
    static func inputs(_ scene: Scene) -> [Q] {
        let f = scene.frame(2)
        let e = f.emitters, g = f.glow
        return [f.eye,f.above,f.ahead,f.right,f.hall.grid,f.hall.fixtures,f.lighting.sun,f.lighting.horizon,
                f.lighting.zenith,f.lighting.tint,f.railLeft,f.railRight,f.optics,f.bounce,
                e.0,e.1,e.2,e.3,e.4,e.5,e.6,e.7,g.0,g.1,g.2,g.3,g.4,g.5,g.6,g.7]
    }

    static func capture(_ scene: Scene,_ board: TrackTimingScreen?,_ url: URL) throws -> Data {
        var f = scene.frame(2)
        if let board {
            let axis = ground(board.forward)
            let center = ground(board.point,board.groundHeight+(board.overhead ? 3.18 : 2.9))
            f.eye = Q(center-axis*1.2,board.overhead ? 0.84 : 1.18)
            f.ahead = Q(axis,0)
            f.right = Q(cross(axis,up),2)
            f.above = Q(up,f.above.w)
            f.selectEmitters(scene.course.roof.emitters)
        }
        let image = NSBitmapImageRep(cgImage:scene.preview(640,320,from:f))
        let data = image.representation(using:.png,properties:[:])!
        try data.write(to:url)
        return data
    }

    static func check(_ event: CircuitID,_ reverse: Bool,_ out: URL, images: Bool) throws -> String {
        let key = event.layoutID+(reverse ? "-reverse" : "")
        let path = URL(fileURLWithPath:"Tracks/Venues/"+event.siteID+".json")
        let doc = try TrackDocument.load(Data(contentsOf:path))
        let old = makeCourse(event.referenceCircuit(reverse),event)
        let new = makeCourse(try doc.comparisonCircuit(layout:event.layoutID,reverse:reverse),event)
        let indoor = event.environment == "Indoor"
        let boardExpected = (indoor && !old.lap.track.hasOvalSeating) || old.lap.track.hasRentalYard || event.isComplex || ((event.localGrounds || event.openGrounds != nil) && old.lap.track.worldCircuit?.kart != .two)
        guard (old.timingScreen != nil) == boardExpected, (new.timingScreen != nil) == boardExpected,
              old.startPanels.count == new.startPanels.count else { throw TrackDocument.Issue(key+" signal inventory") }
        var a = Scene(course:old,pose:old.lap.pose(at:0),camera:.driver,guide:false,compare:false,motion:old.lap.motion(at:0))
        var b = Scene(course:new,pose:a.pose,camera:.driver,guide:false,compare:false,motion:a.motion)
        var trace = ""
        var faces = Set<String>(), frames = Set<String>()
        var states: [(String,TimingScreenData.Phase)] = [("trial",.trial)]
        for n in 1...SprintRace.lampCount { states.append((n == SprintRace.lampCount ? "grid" : "grid-\(n)",.grid(n))) }
        states += [("qualify",.qualifying),("race",.racing(4)),("invalid",.racing(4)),("final",.finalLap(2)),("finish",.finish)]
        for (i,state) in states.enumerated() {
            let (name,phase) = state
            let label = key+"-"+name
            func apply(_ scene: inout Scene) {
                scene.weatherTime = Float(i)*2.375
                scene.nightLighting = i > 0 && indoor
                scene.previewConditions = indoor || i == 0 ? .init() : .init(.showers,tyres:.rain,timeOfDay:.dusk)
                scene.running = i > 0 && name != "finish"
                if case .grid(let n) = phase { scene.startLights = n } else { scene.startLights = nil }
                var info = TimingScreenData()
                info.phase = phase
                if i > SprintRace.lampCount {
                    info.lap = 3
                    info.last = 29.456
                    info.best = 28.713
                    info.lastValid = name != "invalid"
                }
                scene.timingScreenData = info
            }
            apply(&a)
            apply(&b)
            let lighting = inputs(a)
            guard lighting == inputs(b) else { throw TrackDocument.Issue(label+" lighting") }
            let uniformHash = signature(lighting)
            frames.insert(uniformHash)
            var boardHash = "-"
            if let board = old.timingScreen, let imported = new.timingScreen {
                let expected = signature(board.mesh(a.timingScreenData).vertices)
                for (course,display) in [(old,board),(new,imported)] {
                    let face = course.screenFace(display,data:a.timingScreenData,driver:a.driverNumber)
                    guard signature(face.vertices) == expected,
                          face === course.screenFace(display,data:a.timingScreenData,driver:a.driverNumber) else {
                        throw TrackDocument.Issue(label+" stale board")
                    }
                }
                faces.insert(expected)
                boardHash = expected
            }
            // Test panel selection as well as geometry, including the change
            // from paused to green after the final countdown lamp.
            func active(_ scene: Scene) -> [String] {
                let c = scene.course
                let signals = c.startPanels+[c.runningLights,c.pausedLights]
                return scene.staticMeshes.filter { mesh in signals.contains { $0 === mesh } }.map { signature($0.vertices) }
            }
            let lamps = active(a)
            guard lamps == active(b) else { throw TrackDocument.Issue(label+" start lamps") }
            trace += "\(name),\(uniformHash),\(boardHash),"+lamps.joined(separator:" ")+"\n"
            if images && ["trial","grid","qualify","race","invalid","final","finish"].contains(name) {
                try autoreleasepool {
                    let before = try capture(a,old.timingScreen,out.appendingPathComponent(label+"-legacy.png"))
                    let after = try capture(b,new.timingScreen,out.appendingPathComponent(label+"-candidate.png"))
                    guard before == after else { throw TrackDocument.Issue(label+" image drift") }
                }
            }
        }
        guard (!boardExpected || faces.count == states.count), frames.count == states.count else {
            throw TrackDocument.Issue(key+" static display or lighting")
        }
        print(key,faces.count,"faces",frames.count,"frames",old.startPanels.count,"panels")
        return signature(Array(trace.utf8))+"  "+key+"\n"
    }

    static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:false)
        let images = !CommandLine.arguments.contains("--signals-only")
        var rows = [String]()
        for event in CircuitID.migrationInventory where event.checksInfrastructure {
            for reverse in event.directions {
                rows.append(try autoreleasepool { try check(event,reverse,directory,images:images) })
            }
        }
        let trace = rows.sorted().joined()
        try trace.write(to:directory.appendingPathComponent("signals.sha256"),atomically:true,encoding:.utf8)
        let reference = try String(contentsOfFile:"Validation/TrackStudio/signals.sha256",encoding:.utf8)
        guard !rows.isEmpty, trace == reference else { throw TrackDocument.Issue("Inspect the signal traces by route") }
    }
}
