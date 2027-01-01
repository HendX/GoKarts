import AppKit
import simd
@testable import Apex
import RacingCore

// Locate print backings in the actual roof mesh and face each from inside the hall.
@main struct DecalReview {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        for site in EventTrack.all.filter({GameFeatures.shipping.admitsOffline($0)}) {
            let s = Session.mainMenu(storage:nil,features:.shipping)
            s.chooseMode(.trial)
            s.pickTrack(site)
            s.enterGarage()
            s.startEvent()
            s.camera = .driver
            var scene = s.drivingScene
            scene.nightLighting = CommandLine.arguments.contains("--night")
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
                let image = NSBitmapImageRep(cgImage:scene.preview(800,400,from:frame))
                try image.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent("\(site.consumerTitle)-\(design).png"))
            }
            print(site.consumerTitle,designs.sorted())
            precondition(designs.count >= 2)
        }
    }
}
