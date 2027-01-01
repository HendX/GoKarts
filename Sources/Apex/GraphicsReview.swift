import AppKit
import RacingCore
import Metal
import simd

/// Stable regression views. Keep the lap, weather clock and camera transform
/// independent of the frame loop, display scale, user settings and race state.
enum GraphicsReview {
    static func run(_ folder: URL,metal: Bool = false,indoor: Bool = false) throws {
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var manifest = ""
        var geometry = "view,prototypes,placements,visibleInstances,uniqueTriangles,fullDetailTriangles,viewTriangles\n"
        let w = metal && CommandLine.arguments.contains("--4k") ? 3840 : 1440
        let h = w*9/16
        let review: MetalReview?
        if metal {
            guard let gpu = MTLCreateSystemDefaultDevice() else {
                print("Metal unavailable. No GPU measurements or Metal images were produced.")
                exit(2)
            }
            review = try MetalReview(gpu:gpu,width:w,height:h,quality:.current)
        } else {
            print("Software rasteriser with shared material and lighting code")
            review = nil
        }
        func capture(_ name: String, _ course: Course, _ station: Float, _ camera: Camera,
                     _ conditions: TrackConditions = .init(), garage: Bool = false, elevated: Bool = false, pit: Bool = false) throws {
            let m = course.lap.motion(at:station)
            var pose = course.lap.pose(at:station)
            if pit {
                let anchor = Hindmarsh.pits[Hindmarsh.pits.count/4]
                pose.point = anchor.point
                pose.forward = anchor.forward
                if name == "Charging" {
                    pose.point = V(HindmarshPitLane.exitX,-18.5)
                    pose.forward = normalize(V(-0.44,1))
                }
                pose.speed = 0
            }
            var scene = Scene(course:course,pose:pose,camera:camera,
                              guide:false,compare:false,motion:pit ? Motion() : m)
            if name.hasPrefix("Lens"), let value = Int(name.dropFirst(4)) {
                scene.driverLens = DriverLens(rawValue:value)
            }
            if name.hasPrefix("Grid"), let count = Int(name.dropFirst(4)) {
                scene.startLights = count
                scene.running = true
            }
            scene.showroom = garage
            scene.trackside = elevated
            scene.weatherTime = 4
            scene.previewConditions = conditions
            let frame = scene.frame(Float(w)/Float(h))
            manifest += "\(name) \(frame.eye) \(frame.ahead) \(frame.right) \(frame.above) \(frame.lighting) \(frame.surface)\n"
            let image = try review?.capture(scene,name:name) ?? scene.preview(w,h,from:frame)
            try review?.report.write(to:folder.appendingPathComponent("GPU.csv"),atomically:true,encoding:.utf8)
            let bitmap = NSBitmapImageRep(cgImage:image)
            guard let png = bitmap.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to:folder.appendingPathComponent(name+".png"),options:.atomic)
            let index = RenderVisibility(course.landscape)
            let camera = index.visible(RenderVisibility.cameraPlanes(frame))
            if indoor {
                let planes = RenderVisibility.cameraPlanes(frame)
                let roof = RenderVisibility(course.roof).visible(planes)
                let eye = P(frame.eye.x,frame.eye.y,frame.eye.z)
                var unique = course.roof.vertices.count/3, full = unique, total = 0, visible = 0
                var submitted = roof.reduce(0) { $0+$1.count/3 }
                for mesh in course.hallAssets {
                    guard let group = mesh.instances else { continue }
                    let count = mesh.vertices.count/3
                    let seen = group.visible(planes,eye:eye,detailScale:metal ? RenderQuality.current.hallDetail : 1).count
                    if !group.distant {
                        total += group.poses.count
                        full += count*group.poses.count
                    }
                    unique += count
                    submitted += seen*count
                    visible += seen
                }
                geometry += "\(name),\(course.hallAssets.count),\(total),\(visible),\(unique),\(full),\(submitted)\n"
                return
            }
            let near = index.visible(RenderVisibility.lightPlanes(TrackShadow(frame,pixels:1536,range:10)))
            let far = index.visible(RenderVisibility.lightPlanes(TrackShadow(frame,pixels:1536)))
            let triangles = [camera,near,far].map { $0.reduce(0) { $0+$1.count }/3 }
            print(name,course.landscape.vertices.count/3,"static triangles, submitted to camera / near / far",triangles)
        }
        if CommandLine.arguments.contains("--grid-lights") {
            let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
            for count in 0...SprintRace.lampCount { try capture("Grid"+String(count),course,-14,.driver) }
            try manifest.write(to:folder.appendingPathComponent("frames.txt"),atomically:true,encoding:.utf8)
            return
        }
        if CommandLine.arguments.contains("--lenses") {
            let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
            for lens in DriverLens.allCases { try capture("Lens"+String(lens.rawValue),course,12,.driver) }
            try manifest.write(to:folder.appendingPathComponent("frames.txt"),atomically:true,encoding:.utf8)
            return
        }
        if indoor {
            let views: [(Venue,String,[Float])] = [
                (.hindmarsh,"P1",[-10,12,55,112,167,215,0]),
                (.indoor,"Dock",[0,85]),(.auscarts,"Melbourne",[0,100]),
                (.fortWayne,"FortWayne",[0]),(.wandsworth,"Wandsworth",[35]),
                (.stratford,"Stratford",[40]),(.edmonton,"Edmonton",[90]),
                (.warrington,"Warrington",[0,425])
            ]
            for (venue,prefix,stations) in views {
                let t = Circuit(venue)
                let course = Course(track:t,.electric,versus:.electric,previewOnly:true)
                for s in stations {
                    let pit = s == 0 && venue == .hindmarsh
                    try capture(prefix + (pit ? "Pit" : String(Int(s))),course,s,.driver,pit:pit)
                    if pit { try capture("Charging",course,0,.driver,pit:true) }
                }
            }
            for world in WorldCircuit.allCases where world.indoor {
                let t = Circuit(world:world)
                try capture(String(describing:world),Course(track:t,.electric,versus:.electric,previewOnly:true),20,.driver)
            }
            try geometry.write(to:folder.appendingPathComponent("geometry.csv"),atomically:true,encoding:.utf8)
            try manifest.write(to:folder.appendingPathComponent("frames.txt"),atomically:true,encoding:.utf8)
            return
        }
        let m = Course(track:Circuit(kartLayout:.monartoA),.two,versus:.two,previewOnly:true)
        let n = Course(track:Circuit(world:.nuriootpa),.two,versus:.two,previewOnly:true)
        let p = Course(track:Circuit(world:.portElliot),.four,versus:.four,previewOnly:true)
        try capture("Monarto",m,0,.chase)
        try capture("Apex",m,m.lap.track.corners[0].apex-6,.driver)
        try capture("Paddock",m,3,.chase,garage:true)
        try capture("Nuriootpa",n,n.lap.track.corners[1].apex-6,.chase)
        try capture("Rain",n,n.lap.track.corners[1].apex-6,.chase,.init(.wet))
        try capture("Trackside",n,12,.chase,elevated:true)
        try capture("Morning",p,14,.chase,.init(timeOfDay:.morning))
        try capture("Dusk",m,0,.chase,.init(timeOfDay:.dusk))
        try capture("AfterRain",p,14,.chase,.init(.damp))
        try capture("Indoor",Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true),12,.driver)
        try manifest.write(to:folder.appendingPathComponent("frames.txt"),atomically:true,encoding:.utf8)
    }
}

/// Isolated stage timings add command buffer boundaries and cannot be added
/// together to estimate frame time. The frame samples use the shipping pass order.
final class MetalReview {
    private let renderer: MetalRenderer
    private let target: MTLTexture
    private let quality: RenderQuality
    private(set) var report: String

    init(gpu: MTLDevice,width: Int,height: Int,quality: RenderQuality) throws {
        self.quality = quality
        renderer = try MetalRenderer(gpu)
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:width,height:height,mipmapped:false)
        spec.storageMode = .shared
        spec.usage = .renderTarget
        guard let texture = gpu.makeTexture(descriptor:spec) else { throw CocoaError(.fileWriteUnknown) }
        target = texture
        report = "GPU,output,quality,scene,stage,samples,median_ms,p95_ms\n"
        print(gpu.name,width,height,quality.rawValue)
    }

    func capture(_ scene: Scene,name: String) throws -> CGImage {
        var stats: [String:[Double]] = [:]
        let width = target.width, height = target.height
        func draw(_ view: Scene,split: Bool,record: Bool) throws {
            try autoreleasepool {
                let start = ProcessInfo.processInfo.systemUptime
                let success = renderer.render(view,to:target,quality:quality,measure:{ stage,ms in
                    if record { stats[stage,default:[]].append(ms) }
                },split:split)
                guard success else { throw CocoaError(.fileReadUnknown) }
                if !split && record {
                    stats["CPU + GPU serial",default:[]].append((ProcessInfo.processInfo.systemUptime-start)*1000)
                }
            }
        }
        for i in 0..<36 {
            var view = scene
            if !view.showroom && !view.trackside {
                let t = Float(i)/60
                let lap = scene.course.lap
                let station = scene.pose.station+t*abs(scene.pose.speed)
                view = Scene(course:scene.course,pose:lap.pose(at:station),camera:scene.camera,
                             guide:false,compare:false,motion:lap.motion(at:station),running:true,
                             previewConditions:scene.previewConditions,weatherTime:scene.weatherTime+t)
            }
            try draw(view,split:i>=28,record:i>=8)
        }
        for (stage,samples) in stats.sorted(by: { $0.key<$1.key }) {
            let values = samples.sorted()
            let median = values[values.count/2], p95 = values[Int(ceil(Double(values.count)*0.95))-1]
            let label = stage == "Frame" ? "Full GPU frame" : stage
            report += "\(renderer.deviceName),\(width)x\(height),\(quality.rawValue),\(name),\(label),\(values.count),\(median),\(p95)\n"
            print(String(format:"%@  %@  median %.2f ms  p95 %.2f ms",name,label,median,p95))
        }
        // Converge history at the *original* matched camera after the sweep.
        renderer.resetHistory()
        for _ in 0..<9 { try draw(scene,split:false,record:false) }
        var data = Data(count:width*height*4)
        data.withUnsafeMutableBytes { bytes in
            target.getBytes(bytes.baseAddress!,bytesPerRow:4*width,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
        }
        guard let provider = CGDataProvider(data:data as CFData),
              let image = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:4*width,
                                  space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                  bitmapInfo:[.byteOrder32Little,CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipFirst.rawValue)],
                                  provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return image
    }
}
