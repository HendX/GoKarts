import MetalKit
import RacingCore
import simd

enum RenderQuality: String, CaseIterable {
    case performance = "Performance", balanced = "Balanced", ultra = "Ultra"
    static let preference = "apex.renderQuality"
    static var current: Self {
        UserDefaults.standard.string(forKey:preference).flatMap(Self.init(rawValue:)) ?? .balanced
    }
    var hallDetail: Float { self == .performance ? 0.72 : self == .ultra ? 1.3 : 1 }
    var shadowSize: Int { self == .ultra ? 2048 : self == .balanced ? 1536 : 1024 }
    var scale: Float { self == .ultra ? 1 : self == .performance ? 0.68 : 0.88 }
    #if os(macOS)
    // Keep Balanced native through a 2560×1440 pixel budget. Larger
    // Retina windows taper back to the previous scale, never below it.
    func macScale(width: Int, height: Int) -> Float {
        guard self == .balanced else { return scale }
        return min(1,max(scale,sqrt(3_686_400 / Float(max(1,width*height)))))
    }
    #endif
    var taps: Float { self == .ultra ? 16 : self == .balanced ? 9 : 0 }
    var mirrorWidth: Float { self == .ultra ? 1440 : self == .balanced ? 960 : 512 }
}

private struct Resolve {
    var previous: Frame
    var jitter, options, exhaust: Q
}
private struct Cascades {
    var nearLight, farLight: TrackShadow
}

private final class RenderTargets {
    let color, depth, near, far: MTLTexture
    let history: [MTLTexture]
    let glowA, glowB: MTLTexture
    let quality: RenderQuality
    let size: V
    var next = 0
    let requestedScale: Float
    init?(_ gpu: MTLDevice, size: V, quality: RenderQuality, requestedScale: Float) {
        self.requestedScale = requestedScale
        self.quality = quality
        self.size = size
        let scale = max(requestedScale,min(1,960/size.x))
        let w = max(1,Int((size.x*scale).rounded())), h = max(1,Int((size.y*scale).rounded()))
        func tex(_ format: MTLPixelFormat,_ width: Int,_ height: Int,_ name: String) -> MTLTexture? {
            let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:width,height:height,mipmapped:false)
            spec.storageMode = .private
            spec.usage = [.renderTarget,.shaderRead]
            let texture = gpu.makeTexture(descriptor:spec)
            texture?.label = name
            return texture
        }
        let extent = quality.shadowSize
        guard let ga = tex(.rgba16Float,(w+3)/4,(h+3)/4,"Emitter radiance"),
              let gb = tex(.rgba16Float,(w+3)/4,(h+3)/4,"Lens scatter"),
              let color = tex(.rgba16Float,w,h,"Scene radiance"),
              let depth = tex(.depth32Float,w,h,"Camera depth"),
              let near = tex(.depth32Float,extent,extent,"Shadow • kart and kerbs"),
              let far = tex(.depth32Float,extent,extent,"Shadow • track and scenery"),
              let a = tex(.rgba16Float,Int(size.x),Int(size.y),"History A"),
              let b = tex(.rgba16Float,Int(size.x),Int(size.y),"History B") else { return nil }
        glowA = ga
        glowB = gb
        self.color = color
        self.depth = depth
        self.near = near
        self.far = far
        history = [a,b]
    }
}

private enum RendererStartupError: LocalizedError {
    case shaders, artwork, texture
    var errorDescription: String? {
        switch self {
        case .shaders: "The game’s Metal shaders are missing or unreadable. Reinstall this build."
        case .artwork: "The game’s track textures or wall artwork are missing or unreadable. Reinstall this build."
        case .texture: "The graphics device couldn’t prepare the track textures. Close other apps and try again."
        }
    }
}

// Preview captures and MTKView use the same encoders. Split command buffers
// only for isolated GPU stage measurements, never in the presentation loop.
final class MetalRenderer {
    private let gpu: MTLDevice
    var deviceName: String { gpu.name }
    func releaseTargets() {
        targets = nil
        resetHistory()
    }
    func resetHistory() {
        previous = nil
        phase = 0
        lastOffset = .zero
        particles = TrackParticles()
        trails = RubberTrails()
    }
    private let extract, blur: MTLRenderPipelineState
    private let resolve, dust, tread: MTLRenderPipelineState
    private let kartStaging = Mesh()
    private var particles = TrackParticles()
    private var trails = RubberTrails()
    private let probe: MTLTexture
    private var targets: RenderTargets?
    private var previous: Frame?
    private var phase = 0
    private var lastOffset = V.zero
    private static let sequence: [V] = [
        V(0.5,0.3333), V(0.25,0.6667), V(0.75,0.1111), V(0.125,0.4444),
        V(0.625,0.7778), V(0.375,0.2222), V(0.875,0.5556), V(0.0625,0.8889)
    ]
    private var visibility: RenderVisibility?
    private var roofVisibility: RenderVisibility?
    private var course: Course?
    private func submit(_ mesh: Mesh, _ encoder: MTLRenderCommandEncoder, planes: @autoclosure () -> [Q],eye: P? = nil,detailScale: Float = 1) {
        let strideBytes = MemoryLayout<HallPose>.stride
        if let group = mesh.instances {
            let instances = group.visible(planes(),eye:eye,detailScale:detailScale)
            // Metal copies up to 4 KiB per setVertexBytes call.
            let capacity = 4096/strideBytes
            instances.withUnsafeBufferPointer { list in
                for i in stride(from:0,to:list.count,by:capacity) {
                    let count = min(capacity,list.count-i)
                    encoder.setVertexBytes(list.baseAddress!+i,length:count*strideBytes,index:5)
                    encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:mesh.vertices.count,instanceCount:count)
                }
            }
            return
        }
        var identity = HallPose.passthrough
        encoder.setVertexBytes(&identity,length:strideBytes,index:5)
        let index = mesh === course?.landscape ? visibility : mesh === course?.roof ? roofVisibility : nil
        if let visibility = index {
            for range in visibility.visible(planes()) {
                encoder.drawPrimitives(type:.triangle,vertexStart:range.lowerBound,vertexCount:range.count)
            }
        } else {
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:mesh.vertices.count)
        }
    }
    private var buffers = [ObjectIdentifier:MTLBuffer]()
    private let queue: MTLCommandQueue
    private let pipeline, sky, rainfall: MTLRenderPipelineState
    private let shadowPipeline, reflectionPipeline: MTLRenderPipelineState
    private var reflectionTarget: RoadReflectionTarget?
    private let emptyReflection: MTLTexture
    private let surfaceTextures: MTLTexture
    private let depth, rainDepth: MTLDepthStencilState

    init(_ gpu: MTLDevice) throws {
        self.gpu = gpu
// Xcode compiles Scene.metal into the app's default library on all three platforms.
#if !SWIFT_PACKAGE
        guard let library = gpu.makeDefaultLibrary() else { throw RendererStartupError.shaders }
#else
        let resource = Bundle.main.url(forResource:"Scene",withExtension:"metal")
            ?? Bundle.module.url(forResource:"Scene",withExtension:"metal")!
        let library: MTLLibrary
        if let url = Bundle.main.url(forResource:"Scene",withExtension:"metallib"),
           let binary = try? gpu.makeLibrary(URL:url) {
            library = binary
        } else {
            let header = resource.deletingLastPathComponent().appendingPathComponent("Lighting.h")
            let source = try String(contentsOf:resource,encoding:.utf8)
                .replacingOccurrences(of:"#include \"Lighting.h\"",with:String(contentsOf:header,encoding:.utf8))
            library = try gpu.makeLibrary(source:source,options:nil)
        }
#endif
        guard let env = SkyProbe.texture(gpu) else { throw RendererStartupError.texture }
        probe = env
        func program(_ vs: String, _ fs: String, blend: Bool = false) throws -> MTLRenderPipelineState {
            let spec = MTLRenderPipelineDescriptor()
            spec.vertexFunction = library.makeFunction(name:vs)
            spec.fragmentFunction = library.makeFunction(name:fs)
            spec.colorAttachments[0].pixelFormat = .rgba16Float
            if blend, let color = spec.colorAttachments[0] {
                color.isBlendingEnabled = true
                color.sourceRGBBlendFactor = .sourceAlpha
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
                if vs == "treadVertex" { color.writeMask = [.red,.green,.blue] }
            }
            spec.depthAttachmentPixelFormat = .depth32Float

            return try gpu.makeRenderPipelineState(descriptor:spec)
        }
        let shadowSpec = MTLRenderPipelineDescriptor()
        shadowSpec.vertexFunction = library.makeFunction(name:"projectShadow")
        shadowSpec.fragmentFunction = library.makeFunction(name:"castShadow")
        shadowSpec.depthAttachmentPixelFormat = .depth32Float
        shadowPipeline = try gpu.makeRenderPipelineState(descriptor:shadowSpec)
        let post = MTLRenderPipelineDescriptor()
        post.vertexFunction = library.makeFunction(name:"skyVertex")
        post.colorAttachments[0].pixelFormat = .rgba16Float
        post.fragmentFunction = library.makeFunction(name:"lightExtract")
        extract = try gpu.makeRenderPipelineState(descriptor:post)
        post.fragmentFunction = library.makeFunction(name:"lightBlur")
        blur = try gpu.makeRenderPipelineState(descriptor:post)
        post.fragmentFunction = library.makeFunction(name:"resolveFrame")
        post.colorAttachments[0].pixelFormat = .bgra8Unorm
        post.colorAttachments[1].pixelFormat = .rgba16Float
        resolve = try gpu.makeRenderPipelineState(descriptor:post)
        guard let atlas = SurfaceAtlas.shared else { throw RendererStartupError.artwork }
        guard let surfaces = atlas.texture(on:gpu) else { throw RendererStartupError.texture }
        surfaceTextures = surfaces
        reflectionPipeline = try program("reflectScene","reflectionColor")
        let fallback = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:1,height:1,mipmapped:false)
        fallback.usage = .shaderRead
        guard let empty = gpu.makeTexture(descriptor:fallback) else { throw RendererStartupError.texture }
        emptyReflection = empty
        pipeline = try program("project","paint")
        sky = try program("skyVertex","sky")
        dust = try program("particleVertex","particleColor",blend:true)
        tread = try program("treadVertex","treadColor",blend:true)
        rainfall = try program("rainVertex","rainFragment",blend:true)
        let options = MTLDepthStencilDescriptor()
        options.depthCompareFunction = .lessEqual
        options.isDepthWriteEnabled = true
        depth = gpu.makeDepthStencilState(descriptor:options)!
        options.isDepthWriteEnabled = false
        rainDepth = gpu.makeDepthStencilState(descriptor:options)!
        queue = gpu.makeCommandQueue()!
    }
    private func reflectionMap(_ settings: inout RoadReflection, frame: inout Frame, size: V,
                               draws: [(Mesh,MTLBuffer)], scene: Scene, kart: Mesh,
                               gpu: MTLDevice, command: MTLCommandBuffer) -> MTLTexture {
        guard settings.finish.x > 0 else { return emptyReflection }
        let scale = min(0.5,(targets?.quality.mirrorWidth ?? 640)/max(size.x,size.y))
        let width = max(1,Int(size.x*scale)), height = max(1,Int(size.y*scale))
        if reflectionTarget?.color.width != width || reflectionTarget?.color.height != height {
            reflectionTarget = RoadReflectionTarget(device:gpu,width:width,height:height)
        }
        guard let target = reflectionTarget else { settings.finish.x = 0; return emptyReflection }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target.color
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,0)
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = target.depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        guard let pen = command.makeRenderCommandEncoder(descriptor:pass) else { settings.finish.x = 0; return emptyReflection }
        pen.label = "Road reflection"
        pen.setRenderPipelineState(reflectionPipeline)
        pen.setDepthStencilState(depth)
        pen.setVertexBytes(&frame,length:MemoryLayout<Frame>.stride,index:1)
        pen.setFragmentBytes(&frame,length:MemoryLayout<Frame>.stride,index:1)
        pen.setVertexBytes(&settings,length:MemoryLayout<RoadReflection>.stride,index:2)
        for (mesh,buffer) in draws where mesh.instances != nil || mesh === kart || mesh === scene.course.landscape || mesh === scene.course.roof ||
            mesh === scene.course.runningLights || mesh === scene.course.pausedLights ||
            scene.course.startPanels.contains(where:{ $0 === mesh }) {
            pen.setVertexBuffer(buffer,offset:0,index:0)
            submit(mesh,pen,planes:RenderVisibility.cameraPlanes(frame,mirror:settings.plane))
        }
        pen.endEncoding()
        guard let blit = command.makeBlitCommandEncoder() else { settings.finish.x = 0; return emptyReflection }
        blit.generateMipmaps(for:target.color)
        blit.endEncoding()
        return target.color
    }

    @discardableResult
    func render(_ scene: Scene,to output: MTLTexture,drawable: CAMetalDrawable? = nil,
                quality: RenderQuality = .current, measure: ((String,Double) -> Void)? = nil,
                split: Bool = false, sceneScale: Float? = nil,
                gpuTime: (@Sendable (Double) -> Void)? = nil) -> Bool {
        let size = V(Float(output.width),Float(output.height))
        let scale = sceneScale ?? quality.scale
        if targets?.size != size || targets?.quality != quality || targets?.requestedScale != scale {
            targets = RenderTargets(gpu,size:size,quality:quality,requestedScale:scale)
            resetHistory()
        }
        guard let targets, var command = queue.makeCommandBuffer() else { return false }
        func checkpoint(_ name: String) -> Bool {
            command.label = name
            command.commit()
            command.waitUntilCompleted()
            guard command.status == .completed, let next = queue.makeCommandBuffer() else { return false }
            measure?(name,1000*(command.gpuEndTime-command.gpuStartTime))
            command = next
            return true
        }
        if course !== scene.course {
            buffers.removeAll()
            resetHistory()
            course = scene.course
            visibility = RenderVisibility(scene.course.landscape)
            roofVisibility = RenderVisibility(scene.course.roof)
        }
        var frame = scene.frame(size.x/size.y)
        if quality == .performance { frame.bounce.y = min(2,frame.bounce.y) }
        var sceneSize = V(Float(targets.color.width),Float(targets.color.height))
        let prior = previous ?? frame
        let valid = previous != nil && frame.ahead.w == 0 && prior.ahead.w == 0 &&
            frame.eye.w == prior.eye.w && distance_squared(frame.eye,prior.eye)<16 &&
            dot(frame.ahead,prior.ahead)>0.94 && distance_squared(frame.lighting.sun,prior.lighting.sun)<0.01
        let offset = frame.ahead.w == 0 && valid ?
            (Self.sequence[phase%8]*2-V(repeating:1))/sceneSize : .zero
        let jitter = Q(offset.x,offset.y,lastOffset.x,lastOffset.y)
        let shutter: Float = scene.running && !scene.showroom ? 0.18*clamp(abs(scene.pose.speed)/19) : 0
        let exposure: Float = frame.above.w>0 ? 1.03 : 1+frame.lighting.horizon.w*0.09
        let heat = scene.running && scene.model == .two && !scene.camera.framesHUD ? clamp((scene.motion.engineRPM-3000)/8000) : 0
        let tip = scene.pose.point-scene.pose.forward*0.61+left(scene.pose.forward)*0.42
        let exhaust = Q(ground(tip,frame.surface.z+0.332),heat)
        var resolveData = Resolve(previous:prior,jitter:jitter,options:Q(valid ? 0.84 : 0,quality.taps,shutter,exposure),exhaust:exhaust)
        let kart = scene.vehicle(into:kartStaging)
        let draws = (scene.staticMeshes+[kart]).compactMap { mesh -> (Mesh,MTLBuffer)? in
            guard !mesh.vertices.isEmpty else { return nil }
            let key = ObjectIdentifier(mesh)
            guard let buffer = buffers[key] ?? gpu.makeBuffer(bytes:mesh.vertices,length:mesh.vertices.count*MemoryLayout<Vertex>.stride,options:.storageModeShared) else { return nil }
            if mesh !== kart { buffers[key] = buffer }
            return (mesh,buffer)
        }
        var cascades = Cascades(nearLight:TrackShadow(frame,pixels:targets.near.width,range:10),
                                farLight:TrackShadow(frame,pixels:targets.far.width))
        for (map,axes) in [(targets.near,cascades.nearLight),(targets.far,cascades.farLight)] {
            let pass = MTLRenderPassDescriptor()
            pass.depthAttachment.texture = map
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .store
            guard let caster = command.makeRenderCommandEncoder(descriptor:pass) else { return false }
            caster.label = map.label
            if frame.ahead.w == 0 {
                var shadow = axes
                caster.setRenderPipelineState(shadowPipeline)
                caster.setDepthStencilState(depth)
                caster.setDepthBias(0.000045,slopeScale:1.35,clamp:0.001)
                var wind = Q(frame.eye.x,frame.eye.y,frame.eye.z,frame.lighting.tint.w)
                caster.setVertexBytes(&wind,length:MemoryLayout<Q>.stride,index:2)
                caster.setVertexBytes(&shadow,length:MemoryLayout<TrackShadow>.stride,index:1)
                for (mesh,buffer) in draws where scene.castsShadow(mesh,kart:kart) {
                    caster.setVertexBuffer(buffer,offset:0,index:0)
                    submit(mesh,caster,planes:RenderVisibility.lightPlanes(shadow))
                }
            }
            caster.endEncoding()
        }
        if split && !checkpoint("Cascaded shadows") { return false }
        var reflection = RoadReflection(frame:frame,track:scene.course.lap.track,camera:scene.camera)
        let mirror = reflectionMap(&reflection,frame:&frame,size:size,draws:draws,scene:scene,kart:kart,gpu:gpu,command:command)
        if split && reflection.finish.x>0 && !checkpoint("Road reflection") { return false }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = targets.color
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = targets.depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor:pass) else { return false }
        encoder.label = "Linear HDR • sky, circuit, vehicles and precipitation"
        encoder.setFragmentTexture(targets.far,index:0)
        encoder.setFragmentTexture(targets.near,index:3)
        encoder.setFragmentTexture(probe,index:4)
        encoder.setFragmentTexture(surfaceTextures,index:1)
        encoder.setFragmentTexture(mirror,index:2)
        encoder.setFragmentBytes(&reflection,length:MemoryLayout<RoadReflection>.stride,index:4)
        encoder.setFragmentBytes(&cascades,length:MemoryLayout<Cascades>.stride,index:3)
        encoder.setVertexBytes(&frame,length:MemoryLayout<Frame>.stride,index:1)
        encoder.setFragmentBytes(&frame,length:MemoryLayout<Frame>.stride,index:1)
        encoder.setFragmentBytes(&sceneSize,length:MemoryLayout<V>.stride,index:2)
        encoder.setRenderPipelineState(sky)
        encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        encoder.setDepthStencilState(depth)
        encoder.setRenderPipelineState(pipeline)
        let colours = scene.pedalColours
        colours.withUnsafeBytes { bytes in
            encoder.setVertexBytes(bytes.baseAddress!,length:bytes.count,index:2)
        }
        for (mesh,buffer) in draws {
            var lens = Q(offset.x,offset.y,0,mesh === kart ? 1 : 0)
            encoder.setVertexBytes(&lens,length:MemoryLayout<Q>.stride,index:3)
            encoder.setVertexBuffer(buffer,offset:0,index:0)
            submit(mesh,encoder,planes:RenderVisibility.cameraPlanes(frame),
                   eye:P(frame.eye.x,frame.eye.y,frame.eye.z),detailScale:quality.hallDetail)
        }
        trails.update(scene,frame:frame)
        if frame.ahead.w == 0, !trails.strips.isEmpty,
           let buffer = gpu.makeBuffer(bytes:trails.strips,length:trails.strips.count*MemoryLayout<RubberTrails.Segment>.stride,
                                       options:.storageModeShared) {
            var lens = Q(offset.x,offset.y,0,0)
            encoder.setVertexBytes(&lens,length:MemoryLayout<Q>.stride,index:3)
            encoder.setRenderPipelineState(tread)
            encoder.setDepthStencilState(rainDepth)
            encoder.setVertexBuffer(buffer,offset:0,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:trails.strips.count)
        }
        let cloud = particles.update(scene,frame:frame)
        if !cloud.isEmpty, let buffer = gpu.makeBuffer(bytes:cloud,length:cloud.count*MemoryLayout<TrackParticles.Sprite>.stride,options:.storageModeShared) {
            encoder.setRenderPipelineState(dust)
            encoder.setDepthStencilState(rainDepth)
            encoder.setVertexBuffer(buffer,offset:0,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:cloud.count)
        }
        let drops = RainField.drops(frame)
        if !drops.isEmpty, let buffer = gpu.makeBuffer(bytes:drops,length:drops.count*MemoryLayout<Q>.stride,options:.storageModeShared) {
            encoder.setRenderPipelineState(rainfall)
            encoder.setDepthStencilState(rainDepth)
            encoder.setVertexBuffer(buffer,offset:0,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:drops.count)
        }
        encoder.endEncoding()
        if split && !checkpoint("HDR scene") { return false }
        if frame.optics.z > 0 && frame.above.w > 0 && frame.ahead.w == 0 {
            for pass in 0..<3 {
                let target = MTLRenderPassDescriptor()
                target.colorAttachments[0].texture = pass == 1 ? targets.glowB : targets.glowA
                target.colorAttachments[0].loadAction = .dontCare
                target.colorAttachments[0].storeAction = .store
                guard let stage = command.makeRenderCommandEncoder(descriptor:target) else { return false }
                stage.label = ["Emitter highlights","Horizontal scatter","Vertical scatter"][pass]
                stage.setRenderPipelineState(pass == 0 ? extract : blur)
                stage.setFragmentTexture(pass == 0 ? targets.color : pass == 1 ? targets.glowA : targets.glowB,index:0)
                if pass == 0 {
                    var gain = exposure * frame.optics.x
                    stage.setFragmentBytes(&gain,length:MemoryLayout<Float>.stride,index:0)
                } else {
                    var axis = pass == 1 ? SIMD2<Int32>(1,0) : SIMD2<Int32>(0,1)
                    stage.setFragmentBytes(&axis,length:MemoryLayout<SIMD2<Int32>>.stride,index:0)
                }
                stage.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
                stage.endEncoding()
            }
        }
        let post = MTLRenderPassDescriptor()
        for (i,attachment) in [output,targets.history[targets.next]].enumerated() {
            post.colorAttachments[i].texture = attachment
            post.colorAttachments[i].loadAction = .dontCare
            post.colorAttachments[i].storeAction = .store
        }
        guard let final = command.makeRenderCommandEncoder(descriptor:post) else { return false }
        final.label = "Occlusion, reprojection, exposure and display transfer"
        final.setRenderPipelineState(resolve)
        final.setFragmentTexture(targets.glowA,index:3)
        final.setFragmentTexture(targets.color,index:0)
        final.setFragmentTexture(targets.depth,index:1)
        final.setFragmentTexture(targets.history[1-targets.next],index:2)
        final.setFragmentBytes(&frame,length:MemoryLayout<Frame>.stride,index:1)
        final.setFragmentBytes(&resolveData,length:MemoryLayout<Resolve>.stride,index:2)
        var outputSize = size
        final.setFragmentBytes(&outputSize,length:MemoryLayout<V>.stride,index:3)
        final.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        final.endEncoding()
        targets.next = 1-targets.next
        previous = frame
        phase = (phase+1)%8
        lastOffset = offset
        if let drawable {
            if scene.running && !scene.showroom && !scene.circuitPreview && !scene.hero {
                let mode = "Metal · \(gpu.name) · \(quality.rawValue) · \(targets.color.width)×\(targets.color.height) → \(output.width)×\(output.height)"
                command.addCompletedHandler { buffer in
                    if buffer.status == .completed {
                        let seconds = buffer.gpuEndTime-buffer.gpuStartTime
                        RenderTelemetry.shared.record(seconds,mode:mode)
                        gpuTime?(seconds)
                    }
                }
            }
            command.present(drawable)
        }
        if measure != nil { return checkpoint(split ? "Resolve" : "Frame") }
        command.commit()
        return true
    }
}
