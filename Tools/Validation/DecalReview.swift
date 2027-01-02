import AppKit
import simd
@testable import Apex
@testable import RacingCore

// Locate print backings in the actual roof mesh and face each from inside the hall.
@main struct DecalReview {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        if CommandLine.arguments.contains("--migration") {
            for event in CircuitID.migrationInventory where event.checksInfrastructure && event.environment == "Indoor" {
                let path = "Tracks/Venues/"+event.siteID+".json"
                let doc = try TrackDocument.load(Data(contentsOf:URL(fileURLWithPath:path)))
                let old = makeCourse(event.referenceCircuit(false),event)
                let new = makeCourse(try doc.comparisonCircuit(layout:event.layoutID,reverse:false),event)
                for night in [false,true] {
                    func scene(_ course: Course) -> Scene {
                        var scene = Scene(course:course,pose:old.lap.pose(at:0),camera:.driver,
                                          guide:false,compare:false,motion:old.lap.motion(at:0))
                        scene.nightLighting = night
                        return scene
                    }
                    let key = event.layoutID+(night ? "-night" : "-day")
                    let reference = try capture(scene(old),directory,key+"-legacy",close:true)
                    let candidate = try capture(scene(new),directory,key+"-candidate",close:true)
                    guard reference == candidate else { throw TrackDocument.Issue("Print mismatch at "+key) }
                }
            }
            return
        }
        for site in EventTrack.all.filter({GameFeatures.shipping.admitsOffline($0)}) {
            let s = Session.mainMenu(storage:nil,features:.shipping)
            s.chooseMode(.trial)
            s.pickTrack(site)
            s.enterGarage()
            s.startEvent()
            s.camera = .driver
            var scene = s.drivingScene
            scene.nightLighting = CommandLine.arguments.contains("--night")
            _ = try capture(scene,directory,site.consumerTitle)
        }
    }

    @MainActor static func capture(_ scene: Scene,_ directory: URL,_ label: String,close: Bool = false) throws -> [Int:Data] {
        var images = [Int:Data]()
        let vertices = scene.course.roof.vertices
        func position(_ i:Int) -> P {
            let p = vertices[i].position
            return P(p.x,p.y,p.z)
        }
        var designs = Set<Int>()
        for i in stride(from:0,to:vertices.count-5,by:3) {
            let a = position(i), b = position(i+1), c = position(i+2)
            let kind = vertices[i].color.w
            guard a.z < c.z, kind >= 32, kind < 64, Int(kind)%4 == 0 else { continue }
            let design = (Int(kind)-32)/4
            precondition(designs.insert(design).inserted)
            let right = normalize(b-a), front = cross(up,right)
            var frame = scene.frame(2)
            frame.eye = Q((a+c)/2+1.5*(b-a)-front*5.2-up*0.9,2.35)
            frame.right = Q(right,0)
            frame.ahead = Q(normalize(front+up*0.17),0)
            frame.above = Q(normalize(up-front*0.17),frame.above.w)
            if close {
                // A deck or railing can cross the standard sightline. Keep
                // the eye inside the bay and fit the width of all four tiles.
                let depth: Float = 0.46
                frame.eye = Q((a+c)/2+1.5*(b-a)-front*depth,depth*0.9/length(b-a))
                frame.ahead = Q(front,0)
                frame.above = Q(up,frame.above.w)
            }
            let image = NSBitmapImageRep(cgImage:scene.preview(800,400,from:frame))
            let data = image.representation(using:.png,properties:[:])!
            try data.write(to:directory.appendingPathComponent("\(label)-\(design).png"))
            images[design] = data
        }
        print(label,designs.sorted())
        precondition(designs.count >= 2)
        return images
    }
}
