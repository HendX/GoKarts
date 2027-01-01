@testable import Apex
import RacingCore
import AppKit
import simd

// Bake the production mesh builders once. All coordinates remain in metres.
// EK35 is little endian, with the same 48-byte vertices and 41 float4 view as Metal.
@main struct Export {
    @MainActor static func main() throws {
        let output = URL(fileURLWithPath:CommandLine.arguments[1])
        let root = output.deletingLastPathComponent()
        let catalogue = root.deletingLastPathComponent().appendingPathComponent("Validation/Portable")
        if CommandLine.arguments.last == "garage" {
            try CatalogueExport.write(to:catalogue)
            let venue = Course(track:Circuit(.hindmarsh),.electric,versus:.electric)
            var previews = [String:Routes.Preview]()
            for site in OfflineCircuits.library {
                let track = site.circuit(reverse:false,terrain:nil)
                let heights = (0..<192).map { i -> Float in
                    let station = track.length*Float(i)/192
                    return track.height(at:track.section(station).point,station:station)
                }
                let mean = heights.reduce(0,+)/192
                let multi = heights.max()! - heights.min()! > 1
                previews[site.name] = Routes.Preview(north:CircuitMapPlan(track).north,
                    badge:site.admission.badge, elevated:heights.map { multi && $0 > mean })
            }
            try JSONEncoder().encode(previews).write(to:root.appendingPathComponent("previews.json"))
            try wardrobe(root,course:venue,drive:Drive(venue.lap))
            return
        }
        if CommandLine.arguments.count == 3 {
            let entries = try Routes.entries(catalogue.appendingPathComponent("venues.json"))
            for id in entries.flatMap(\.layouts) {
                try autoreleasepool {
                    let track = Routes.circuit(id)!
                    precondition(OfflineCircuits.library.contains(where:{$0.name == id}))
                    print("Layout",id,track.length)
                    try bake(root.appendingPathComponent(Routes.file(id)),track:track,worldOnly:true)
                }
            }
            return
        }
        try bakeInterface(root.appendingPathComponent("interface.bin"))
        try bake(output,track:Circuit(.hindmarsh),worldOnly:false)
    }
    static func bake(_ output:URL,track:Circuit,worldOnly:Bool) throws {
        precondition(MemoryLayout<Vertex>.stride == 48 && MemoryLayout<Frame>.stride == 656)
        let course = Course(track:track,.electric,versus:.electric)
        let drive = Drive(course.lap)
        let pose = drive.pose
        let base = Scene(course:course,pose:pose,camera:.driver,guide:false,compare:false,motion:drive.motion,running:true)
        guard let atlas = SurfaceAtlas.shared else { throw CocoaError(.fileReadNoSuchFile) }
        var data = Data((worldOnly ? "EKW2":"EK35").utf8)
        func write<T>(_ value:T) { withUnsafeBytes(of:value) { data.append(contentsOf:$0) } }
        func mesh(_ vertices:[Vertex]) {
            precondition(vertices.count%3 == 0)
            write(UInt32(vertices.count))
            vertices.withUnsafeBytes { data.append(contentsOf:$0) }
        }
        if worldOnly {
            write(base.frame(16/9))
        } else {
            data.append(contentsOf:atlas.levels[0])
            SkyProbe.pixels.prefix(512*256).withUnsafeBytes { data.append(contentsOf:$0) }
        }
        // Static fixtures cast into one world-space depth map. The moving kart
        // keeps the procedural contact shading in Lighting.h.
        var light = base.frame(16/9)
        light.eye = Q(ground(course.lap.track.mapCenter),1)
        light.ahead = .zero
        let empty = Mesh()
        let casters = base.staticMeshes.filter { base.castsShadow($0,kart:empty) }.map { $0.expandedHall(.zero) }
        let shadows = PreviewShadow(light,casters:casters,size:2048,range:64)
        write(shadows.axes.horizontal)
        write(shadows.axes.vertical)
        write(shadows.axes.depth)
        shadows.depths.withUnsafeBytes { data.append(contentsOf:$0) }
        var world = [Vertex]()
        var batches = [Q]()
        // Keep the near and far detail layers mutually exclusive.
        func append(_ vertices:[Vertex], limit:Float = 0) {
            for start in stride(from:0,to:vertices.count,by:1536) {
                let part = vertices[start..<min(vertices.count,start+1536)]
                var lo = part.first!.position, hi = lo
                for v in part {
                    lo = simd_min(lo,v.position)
                    hi = simd_max(hi,v.position)
                }
                let mid = (lo+hi)/2
                let span = hi-lo
                batches.append(Q(mid.x,mid.y,mid.z,length(P(span.x,span.y,span.z))/2))
                batches.append(Q(Float(world.count),Float(part.count),limit,0))
                world += part
            }
        }
        for m in base.staticMeshes {
            if let batch = m.instances {
                for part in batch.poses {
                    let target = Mesh()
                    target.origin = part.point
                    target.forward = ground(part.forward)
                    target.appendRigidBody(m.vertices)
                    append(target.vertices,limit:batch.distant ? -batch.limit : batch.limit)
                }
            } else { append(m.vertices) }
        }
        if let display = course.timingScreen {
            append(course.screenFace(display,data:base.timingScreenData,driver:base.driverNumber).vertices)
        }
        write(UInt32(batches.count/2))
        batches.withUnsafeBytes { data.append(contentsOf:$0) }
        mesh(world)
        print("World vertices",world.count,"start",pose.point,pose.forward)
        if worldOnly {
            try data.write(to:output,options:.atomic)
            return
        }
        for camera in [Camera.driver,.chase] {
            let motion = drive.motion
            let scene = Scene(course:course,pose:pose,camera:camera,guide:false,compare:false,motion:motion,running:true)
            let frame = scene.frame(16/9)
            write(frame)
            let png = NSBitmapImageRep(cgImage:scene.preview(960,540)).representation(using:.png,properties:[:])!
            try png.write(to:output.deletingLastPathComponent().appendingPathComponent(camera == .driver ? "mac-driver.png":"mac-chase.png"))
            print(camera,frame.eye,frame.ahead,frame.contact,frame.wheels)
            for step in -2...2 {
                let vertices = sample(course,drive,camera,step,nil)
                print(step,vertices.count)
                mesh(vertices)
            }
        }
        // Three compatible steering samples per numbered rival, in kart-local metres.
        let field = SprintRace(course.lap,difficulty:.club,opponents:7)
        for car in field.entrants.sorted(by:{ $0.number < $1.number }) {
            for step in -1...1 {
                var local = pose, motion = Motion()
                local.forward = V(0,1)
                local.point = .zero
                local.input.steering = Float(step)
                motion.roadAngle = Float(step)*0.46
                var model = Scene(course:course,pose:local,camera:.chase,guide:false,compare:false,motion:motion,running:true)
                model.showroom = true
                model.driverNumber = car.number
                model.driverPaint = rgb(car.paint)
                // EK35 adds a neck pivot and first helmet vertex before each
                // rival mesh. The helmet is authored at rest, in kart space.
                let baked = model.vehicle()
                guard let range = baked.helmetRange, range.upperBound == baked.vertices.count,
                      !range.isEmpty else { preconditionFailure("Expected terminal helmet geometry") }
                write(Q(model.rider.neck,Float(range.lowerBound)))
                mesh(baked.vertices)
            }
        }
        try data.write(to:output,options:.atomic)
    }
    static func bakeDigits(_ dash: Mesh, _ screen: P) {
        let white = rgb(0xd9e6ec), green = rgb(0x54dfc3)
        // The vertex shader selects glyphs using live speed and centiseconds.
        func digit(_ index:Int,_ center:P,_ size:Float,_ color:P) {
            for value in 0...9 {
                let start = dash.vertices.count
                dash.word(String(value),center,size,color,material:22)
                for j in start..<dash.vertices.count {
                    dash.vertices[j].normal.w = -Float(100+index*10+value)
                }
            }
        }
        for i in 0..<2 { digit(i,screen+P(-0.026+(Float(i)-0.5)*6*0.034/7,0,0.015),0.034,white) }
        for (i,slot) in [0,2,3,5,6].enumerated() {
            digit(i+2,screen+P(Float(slot-3)*0.018,0,-0.023),0.021,green)
        }
        dash.word(" :  .  ",screen-up*0.023,0.021,green,material:22)
    }

    static func sample(_ course:Course,_ drive:Drive,_ camera:Camera,_ step:Int,_ look:DriverLook?) -> [Vertex] {
        var motion = drive.motion
        let pose = drive.pose
        motion.roadAngle = Float(step)*0.23
        var local = pose
        local.forward = V(0,1)
        local.point = .zero
        local.input.steering = Float(step)/2
        var model = Scene(course:course,pose:local,camera:camera,guide:false,compare:false,motion:motion,running:true)
        model.appearance = look
        model.driverPaint = look?.body.paint
        model.showroom = true // Exclude the fixed venue timing board.
        let mesh = Mesh()
        if camera == .driver { mesh.instrumentDigits = bakeDigits }
        var vertices = model.vehicle(into:mesh).vertices
        if look != nil && camera == .chase {
            // Replace the stock rear number in-place, preserving each board's ink.
            let origin = P(0,-0.548,0.885)
            let glyphs = Mesh()
            glyphs.word(String(model.driverNumber),origin,0.174,.zero)
            let first = glyphs.vertices[0].position
            guard let start = vertices.firstIndex(where:{ $0.position == first }) else {
                preconditionFailure("Rear plate moved")
            }
            let range = start..<(start+glyphs.vertices.count)
            precondition(vertices[range].map(\.position) == glyphs.vertices.map(\.position))
            let c = vertices[start].color
            glyphs.vertices.removeAll()
            for slot in 0...1 {
                for digit in 0...9 {
                    let offset = glyphs.vertices.count
                    let dx:Float = (slot == 0 ? -3 : 3)*0.174/7
                    glyphs.word(String(digit),origin+P(dx,0,0),0.174,P(c.x,c.y,c.z))
                    for j in offset..<glyphs.vertices.count {
                        glyphs.vertices[j].normal.w = -Float(200+slot*10+digit)
                    }
                }
            }
            vertices.replaceSubrange(range,with:glyphs.vertices)
        }
        return vertices
    }
}
