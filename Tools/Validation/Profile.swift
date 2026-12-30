@testable import Apex
import RacingCore
import Foundation
import simd

@main struct Profile {
    static func now() -> Double { ProcessInfo.processInfo.systemUptime * 1000 }
    static func main() {
        let sampleStride = CommandLine.arguments.contains("--all-vertices") ? 1 : 113
        print("venue,opponents,load_ms,drive_tick_us,ai_tick_us,frame_p50_ms,frame_p95_ms,mesh_p50_ms,mesh_p95_ms,visibility_p50_ms,dynamic_vertices,static_mesh_bytes,vertex_sample")
        for (id,track,v) in [("P1",Circuit(.hindmarsh),Vehicle.electric),("Nuriootpa",Circuit(world:.nuriootpa),.two)] {
            let start = now()
            let course = Course(track:track,v,versus:v)
            let load = now()-start
            let index = RenderVisibility(course.landscape)
            let bytes = ([course.landscape,course.roof]+course.hallAssets).reduce(0){$0+$1.vertices.count*MemoryLayout<Vertex>.stride}
            for count in [0,3] {
                var drive = Drive(rolling:course.lap,at:0)
                var race = SprintRace(course.lap,withRivals:count>0)
                var sim = [Double](), ai = [Double](), frame = [Double](), model = [Double](), visible = [Double]()
                let staging = Mesh()
                var vertices = 0, checksum: UInt64 = 0
                for tick in -12..<144 {
                    let a = now()
                    drive.advance(1/120,Controls(gas:0.75),digital:false)
                    let b = now()
                    race.advance(1/120)
                    race.resolveContacts(with:&drive,playerActive:false)
                    let c = now()
                    let scene = Scene(course:course,pose:drive.pose,camera:.driver,guide:false,compare:false,motion:drive.motion,running:true,racers:race.entrants)
                    let view = scene.frame(16/9)
                    let d = now()
                    let mesh = scene.vehicle(into:staging)
                    let e = now()
                    let planes = RenderVisibility.cameraPlanes(view)
                    let draw = index.visible(planes)
                    let f = now()
                    if tick < 0 { continue }
                    sim.append((b-a)*1000)
                    ai.append((c-b)*1000)
                    frame.append(f-a)
                    model.append(e-d)
                    visible.append(f-e)
                    vertices += mesh.vertices.count
                    // In full comparisons isolate vehicle geometry from the
                    // visible landscape batches, which change with scenery.
                    if sampleStride != 1 { checksum &+= UInt64(draw.count) }
                    for i in stride(from:0,to:mesh.vertices.count,by:sampleStride) {
                        let v = mesh.vertices[i]
                        for x in [v.position,v.normal,v.color] {
                            for channel in 0..<4 { checksum = checksum &* 31 &+ UInt64(x[channel].bitPattern) }
                        }
                    }
                }
                func p(_ input: [Double],_ percentile: Double = 0.5) -> String {
                    String(format:"%.4f",input.sorted()[Int(Double(input.count)*percentile)])
                }
                print([id,String(count),p([load]),p(sim),p(ai),p(frame),p(frame,0.95),p(model),p(model,0.95),p(visible),String(vertices/144),String(bytes),String(checksum)].joined(separator:","))
            }
        }
    }
}
