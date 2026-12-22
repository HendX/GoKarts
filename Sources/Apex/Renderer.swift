import SwiftUI
import MetalKit
import simd
import RacingCore

final class Course {
    let lap: Lap
    lazy var mapPlan = CircuitMapPlan(lap.track,pit:lap.pitLane)
    lazy var circuitFraming = CircuitFraming(lap.track,pit:lap.pitLane)
    let reference: Lap
    private var lastGuide: (forecast: PedalForecast, time: Float, station: Float, speed: Float, tyreGrip: Float)?
    func liveGuide(_ p: Pose, time: Float, tyreGrip: Float = 1) -> PedalForecast {
        if let old = lastGuide, old.time == time && old.station == p.station && old.speed == p.speed && old.tyreGrip == tyreGrip { return old.forecast }
        var forecast = lap.pedalGuide.forecast(at:p.station,speed:p.speed,tyreGrip:tyreGrip)
        if let old = lastGuide { forecast.blendPaint(from:old.forecast,segments:lap.track.count,dt:time-old.time) }
        lastGuide = (forecast,time,p.station,p.speed,tyreGrip)
        return forecast
    }
    lazy var kartOnFormulaLine: Lap? = {
        if lap.vehicle == .formula { return lap.drivingFormulaLine(in:reference.vehicle) }
        if reference.vehicle == .formula { return reference.drivingFormulaLine(in:lap.vehicle) }
        return nil
    }()
    // The geometric centre and the closest point on the demo line can
    // differ. Reuse the very same apex measurement as the line lesson.
    private lazy var apexes = lap.track.corners.map { $0.apex+CornerStudy(lap,$0).apexOffset }
    lazy var leanTiming = LeanTiming(lap:lap,apexes:apexes)
    func apex(_ corner: Corner) -> Float { apexes[corner.number-1] }
    private var markers = [Int:Mesh]()
    func gates(for run: CornerRun) -> Mesh {
        if let existing = markers[run.turn.number] { return existing }
        let mesh = Mesh()
        mesh.drillMarkers(run)
        mesh.followGround(lap.track)
        markers[run.turn.number] = mesh
        return mesh
    }
    lazy var timingScreen = TrackTimingScreen(track:lap.track)
    private var screenFaces: [Int:(TimingScreenData,Mesh)] = [:]
    func screenFace(_ display: TrackTimingScreen,data: TimingScreenData,driver: Int) -> Mesh {
        if let cached = screenFaces[driver], cached.0 == data { return cached.1 }
        let mesh = display.mesh(data)
        screenFaces[driver] = (data,mesh)
        return mesh
    }
    lazy var kartShells = KartShellCache(portElliot:lap.track.worldCircuit == .portElliot)
    let runningLights = Mesh(), pausedLights = Mesh(), mapEdges = Mesh()
    let secondLine = Mesh(), roof = Mesh(), landscape = Mesh(), line = Mesh(), alternative = Mesh()
    // The driver can move the braking target between runs on the same
    // course. Keep the track fixed and reuse the guide for each target.
    private var trainingLines = [Float:Mesh]()
    func trainingLine(_ plan: FormulaPlan, brake: Float) -> Mesh {
        if let existing = trainingLines[brake] { return existing }
        let mesh = Mesh()
        mesh.trainingGuide(plan,brake:brake)
        trainingLines[brake] = mesh
        return mesh
    }
    init(_ plan: FormulaPlan) {
        lap = plan.lap
        reference = plan.lap
        landscape.trainingGround(plan)
    }
    convenience init(_ race: GrandPrix, setup: FormulaSetup, conditions: TrackConditions = TrackConditions(), terrain: TerrainGrid? = nil) {
        var track = Circuit(grandPrix:race)
        track.conditions = conditions
        track.terrain = terrain
        self.init(formula:track,setup:setup)
    }
    init(formula track: Circuit,setup: FormulaSetup) {
        lap = Lap(track,.formula,setup:setup)
        reference = lap
        landscape.buildTrack(track,groove:lap)
        line.buildLine(lap,comparison:false)
        landscape.followGround(track)
        line.followGround(track)
    }
    convenience init(_ venue: Venue,_ vehicle: Vehicle, versus: Vehicle) {
        self.init(track:Circuit(venue),vehicle,versus:versus)
    }
    init(track: Circuit,_ vehicle: Vehicle, versus: Vehicle, previewOnly: Bool = false) {
        let venue = track.venue
        lap = Lap(track,vehicle)
        reference = previewOnly ? lap : Lap(track,versus)
        landscape.buildTrack(track,groove:lap)
        let site = track.isReversed ? track.reversed() : track
        if venue == .hindmarsh {
            roof.hindmarshHall(site)
            runningLights.hindmarshSignals(site,running:true)
            pausedLights.hindmarshSignals(site,running:false)
        } else if venue.reconstruction != nil || (track.worldCircuit != nil && venue.isIndoor) {
            roof.indoorHall(track,roof:true)

        }
        else if venue.isIndoor { roof.ceiling(); roof.dockDetails() }
        if venue.isIndoor { roof.ceilingLights(HallLighting(site)) }
        if venue != .hindmarsh && track.deckRoute == nil { roof.turnMarkers(track) }
        if track.kartLayout != nil { mapEdges.kartMapEdges(track) }
        if previewOnly {
            landscape.followGround(track); roof.followGround(track)
            return
        }
        line.buildLine(lap,comparison:false)
        secondLine.buildLine(reference,comparison:false)
        alternative.buildLine(reference,comparison:true)
        for mesh in [landscape,roof,mapEdges,line,secondLine,alternative] { mesh.followGround(track) }
    }
}

struct Scene {
    let course: Course
    let pose: Pose
    let camera: Camera
    let guide, compare: Bool
    let motion: Motion
    var posture: Posture = .neutral
    var livePedals: PedalForecast?
    var driverNumber = 27
    var driverPaint: P? = nil
    var second = false
    var running = false
    var ghost: Pose?
    var lean: LeanReading?
    var racers: [RaceEntry] = []
    var previewConditions: TrackConditions?
    var showroomVehicle: Vehicle?
    var showroom = false
    var hero = false
    var circuitPreview = false
    var trackside = false
    var lookingBack = false
    var gates: Mesh?
    var trainingLine: Mesh?
    var seatOffset: Float = 0
    var timingScreenData = TimingScreenData()
    var weatherTime: Float = 0
    var model: Vehicle { showroomVehicle ?? (second ? course.reference.vehicle : course.lap.vehicle) }
    var rider: Driver { Driver(motion,model,posture,seatOffset:seatOffset) }
    func castsShadow(_ mesh: Mesh,kart: Mesh) -> Bool {
        mesh === kart || mesh === course.landscape || (mesh === course.roof && course.lap.track.venue == .hindmarsh)
    }
    func frame(_ aspect: Float) -> Frame {
        var frame = Frame(camera,pose,model,course.lap.track,aspect,motion,rider,framing:course.circuitFraming,conditions:previewConditions,weatherTime:weatherTime)
        if trackside {
            let track = course.lap.track
            let span = track.venue.isIndoor ? Float(14) : 32
            let station = (floor(pose.station/span)+1)*span
            let q = track.section(station), bend = track.corner(at:pose.station)
            let point = q.across(-bend.sign*track.width(at:station)*0.48)
            let eye = ground(point,track.height(at:point,station:station)+(track.venue.isIndoor ? 2.8 : 4.6))
            let subject = ground(pose.point,track.height(at:pose.point,station:pose.station)+0.4)
            let axis = normalize(subject-eye), side = normalize(cross(axis,up))
            // Keep the classified kart in the clear part of the results view.
            let ahead = normalize(axis-side*0.24), right = normalize(cross(ahead,up))
            frame.eye = Q(eye,2.15); frame.ahead = Q(ahead,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,ahead),frame.above.w)
        } else if circuitPreview && course.lap.track.deckRoute != nil {
            // Look over the perimeter and lift the roof to expose both levels.
            // A camera on the driving line can be underneath another deck.
            let track = course.lap.track, span = max(track.mapSpan.x,track.mapSpan.y)
            let aim = ground(track.mapCenter,1.6)
            let eye = aim+P(-0.23*span,-0.47*span,max(17,0.52*span))
            let forward = normalize(aim-eye), right = normalize(cross(forward,up))
            frame.eye = Q(eye,1.55); frame.ahead = Q(forward,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,forward),frame.above.w)
        } else if circuitPreview, let site = course.lap.track.worldCircuit,
                  VenueScenery(site) != nil {
            let track = course.lap.track
            let q = track.section(0)
            let inside: Float = dot(track.mapCenter-q.point,left(q.forward))>=0 ? 1 : -1
            let sight = site == .wackersdorf ? Float(31) : 20
            let spot = q.across(inside*(track.width+5))-q.forward*sight
            let aim = q.across(-inside*(track.wallOffset+5))+q.forward*8
            let eye = ground(spot,track.height(at:spot,station:0)+(site == .bahrain ? 8.4 : 5.2))
            let axis = normalize(ground(aim,track.height(at:aim,station:0)+1.8)-eye)
            let right = normalize(cross(axis,up))
            frame.eye = Q(eye,1.35); frame.ahead = Q(axis,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,axis),frame.above.w)
        } else if circuitPreview {
            let track = course.lap.track, indoor = track.venue.isIndoor
            let station = pose.station-(indoor ? 6 : 22)
            let road = track.section(station)
            let outside = -track.corner(at:pose.station).sign
            let spot = road.across(outside*track.width(at:station)*0.32)
            let eye = ground(spot,track.height(at:spot,station:station)+(indoor ? 3.1 : 7.2))
            let next = track.section(pose.station+(indoor ? 3 : 7))
            let aim = ground(next.point,track.height(at:next.point,station:pose.station)+0.45)
            let forward = normalize(aim-eye), right = normalize(cross(forward,up))
            frame.eye = Q(eye,1.55)
            frame.ahead = Q(forward,0); frame.right = Q(right,aspect)
            frame.above = Q(cross(right,forward),frame.above.w)
        } else if lookingBack {
            let h: Float = model == .formula ? 1.03 : 0.93
            let rear = pose.point-pose.forward*(model == .formula ? 1.9 : 0.65)
            let eye = ground(rear,course.lap.track.height(at:rear,station:pose.station)+h)
            let ahead = normalize(ground(-pose.forward,-0.075)), right = normalize(cross(ahead,up))
            frame.eye = Q(eye,1.6); frame.ahead = Q(ahead,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,ahead),frame.above.w)
        } else if showroom {
            let size: Float = model == .formula ? 1.6 : 1
            let center = ground(pose.point,course.lap.track.height(at:pose.point,station:pose.station)+0.52*size)
            let eye = center+ground(pose.forward*3.7+left(pose.forward)*3.6,1.9)*size
            let ahead = normalize(center-eye), right = normalize(cross(ahead,up))
            let zoom: Float = hero ? 3.8 : 4.3
            let shift = hero ? right*distance(eye,center)*aspect*0.46/zoom : .zero
            frame.eye = Q(eye-shift,zoom)
            frame.ahead = Q(ahead,0); frame.right = Q(right,aspect)
            frame.above = Q(cross(right,ahead),frame.above.w)
        }
        return frame
    }
    func vehicle() -> Mesh {
        let mesh = Mesh()
        let p1Rental = course.lap.track.venue == .hindmarsh && model == .electric
        let defaultPaint = course.lap.track.worldCircuit == .portElliot && model == .four ? rgb(0xbd5640) : (p1Rental ? rgb(0xc92c35) : lime)
        if !lookingBack {
            mesh.buildVehicle(pose,model,camera,motion,posture,rider,lean:lean,
                          kartPaint:defaultPaint,livery:driverPaint,rentalNumber:p1Rental ? driverNumber : nil,raceNumber:driverNumber,shells:course.kartShells)
            mesh.followSlope(course.lap.track,at:pose.point,station:pose.station)
        }
        for car in racers where distance(car.pose.point,pose.point) < 100 || camera == .map {
            let m = car.motion ?? course.lap.motion(at:car.pose.station)
            let rival = Mesh()
            rival.buildVehicle(car.pose,model,.chase,m,.neutral,Driver(m,model,.neutral),livery:rgb(car.paint),rentalNumber:p1Rental ? car.number : nil, raceNumber:car.number,shells:course.kartShells)
            rival.followSlope(course.lap.track,at:car.pose.point,station:car.pose.station)
            mesh.vertices.append(contentsOf:rival.vertices)
        }
        if let ghost {
            let delta = ghost.point-pose.point
            let gap = length(delta)
            let fade = clamp((gap-(model == .formula ? 3.4 : 1.45))/1.7)
            if fade > 0 && gap < 65 && (camera == .high || camera == .map || dot(delta,lookingBack ? -pose.forward : pose.forward) > 0) {
                var m = course.lap.motion(at:ghost.station)
                m.roadAngle = ghost.input.steering*0.46
                let rival = Mesh()
                rival.buildVehicle(ghost,model,.chase,m,.neutral,Driver(m,model,.neutral),rentalNumber:p1Rental ? 27 : nil,shells:course.kartShells)
                rival.followSlope(course.lap.track,at:ghost.point,station:ghost.station)
                mesh.vertices.reserveCapacity(mesh.vertices.count+rival.vertices.count)
                for var v in rival.vertices {
                    let light = (v.color.x+v.color.y+v.color.z)/3
                    v.color = Q(cyan*(0.48+light*0.8)+white*light*0.25,-fade*0.75)
                    mesh.vertices.append(v)
                }
            }
        }
        if model != .formula && !showroom && camera != .map && camera != .high,
           let display = course.timingScreen, distance_squared(display.point,pose.point) < 100*100 {
            mesh.vertices.append(contentsOf:course.screenFace(display,data:timingScreenData,driver:driverNumber).vertices)
        }
        return mesh
    }
    // Header followed by packed RGB colours, indexed from the vehicle's
    // segment. Metal copies this small window into the command buffer.
    var pedalColours: [UInt32] {
        guard let livePedals else { return [0,0,0] }
        var words = [UInt32(course.lap.track.count),UInt32(livePedals.firstSegment),UInt32(livePedals.actions.count)]
        for demand in livePedals.paintDemand {
            let tint = pedalTint(demand)*255
            words.append(UInt32(tint.x.rounded())<<16 | UInt32(tint.y.rounded())<<8 | UInt32(tint.z.rounded()))
        }
        return words
    }

    var staticMeshes: [Mesh] {
        var meshes = [course.landscape]
        if camera == .map && !course.mapEdges.vertices.isEmpty { meshes.append(course.mapEdges) }
        if !course.roof.vertices.isEmpty && (lookingBack || camera != .high && camera != .map) {
            meshes.append(course.roof)
            if !course.runningLights.vertices.isEmpty {
                meshes.append(running ? course.runningLights : course.pausedLights)
            }
        }
        if guide { meshes.append(trainingLine ?? (second ? course.secondLine : course.line)) }
        if compare { meshes.append(course.alternative) }
        if let gates { meshes.append(gates) }
        return meshes
    }
}

struct Viewport: NSViewRepresentable {
    let scene: Scene
    func makeNSView(context: Context) -> NSView {
        if let gpu = MTLCreateSystemDefaultDevice() {
            do { return try MetalScene(gpu) }
            catch { NSLog("Metal setup failed: %@", String(describing:error)) }
        }
        return NSImageView()
    }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by:CGSize(width:800,height:370))
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        if let metal = nsView as? MetalScene {
            metal.scene = scene
            metal.needsDisplay = true
        } else if let image = nsView as? NSImageView {
            image.imageScaling = .scaleAxesIndependently
            let aspect = nsView.bounds.width / max(1,nsView.bounds.height)
            let height = aspect > 0 ? Int(880/max(1,aspect)) : 396
            image.image = NSImage(cgImage: scene.preview(880,max(100,height)),size:.zero)
        }
    }
}

// World-space sunlight projection. Snap the horizontal and vertical coordinates
// to whole texels so the shadow map stays still as the camera follows the kart.
struct TrackShadow {
    var horizontal, vertical, depth: Q
    init(_ frame: Frame, pixels: Int) {
        let lamp = frame.above.w > 0 ? normalize(P(-0.35,-0.24,0.90)) : P(frame.lighting.sun.x,frame.lighting.sun.y,frame.lighting.sun.z)
        let side = normalize(cross(up,lamp)), top = cross(lamp,side)
        let reach: Float = frame.above.w > 0 ? 33 : 58
        let ahead = P(frame.ahead.x,frame.ahead.y,frame.ahead.z)
        let center = P(frame.eye.x,frame.eye.y,frame.eye.z)+ahead*reach*0.42
        let texel = 2*reach/Float(pixels)
        func axis(_ direction: P) -> Q {
            Q(direction/reach,-(dot(center,direction)/texel).rounded()*texel/reach)
        }
        horizontal = axis(side)
        vertical = axis(top)
        depth = Q(-lamp/(reach*5),0.5+dot(center,lamp)/(reach*5))
    }
}

final class MetalScene: MTKView {
    var scene: Scene?
    private var course: Course?
    private var buffers = [ObjectIdentifier:MTLBuffer]()
    private let queue: MTLCommandQueue
    private let pipeline, sky, rainfall: MTLRenderPipelineState
    private let shadowPipeline, reflectionPipeline: MTLRenderPipelineState
    private var reflectionTarget: RoadReflectionTarget?
    private let emptyReflection: MTLTexture
    private let shadowMap, surfaceTextures: MTLTexture
    private let depth, rainDepth: MTLDepthStencilState

    init(_ gpu: MTLDevice) throws {
        let resource = Bundle.main.url(forResource:"Scene",withExtension:"metal")
            ?? Bundle.module.url(forResource:"Scene",withExtension:"metal")!
        let library: MTLLibrary
        if let url = Bundle.main.url(forResource:"Scene",withExtension:"metallib"),
           let binary = try? gpu.makeLibrary(URL:url) {
            library = binary
        } else {
            library = try gpu.makeLibrary(source:String(contentsOf:resource,encoding:.utf8),options:nil)
        }
        let samples = gpu.supportsTextureSampleCount(4) ? 4 : 1
        func program(_ vs: String, _ fs: String, blend: Bool = false, singleSample: Bool = false) throws -> MTLRenderPipelineState {
            let spec = MTLRenderPipelineDescriptor()
            spec.vertexFunction = library.makeFunction(name:vs)
            spec.fragmentFunction = library.makeFunction(name:fs)
            spec.colorAttachments[0].pixelFormat = .bgra8Unorm
            if blend, let color = spec.colorAttachments[0] {
                color.isBlendingEnabled = true
                color.sourceRGBBlendFactor = .sourceAlpha
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            }
            spec.depthAttachmentPixelFormat = .depth32Float
            spec.rasterSampleCount = singleSample ? 1 : samples
            return try gpu.makeRenderPipelineState(descriptor:spec)
        }
        let shadowSpec = MTLRenderPipelineDescriptor()
        shadowSpec.vertexFunction = library.makeFunction(name:"projectShadow")
        shadowSpec.depthAttachmentPixelFormat = .depth32Float
        shadowPipeline = try gpu.makeRenderPipelineState(descriptor:shadowSpec)
        let texture = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:1536,height:1536,mipmapped:false)
        texture.storageMode = .private
        texture.usage = [.renderTarget,.shaderRead]
        guard let map = gpu.makeTexture(descriptor:texture) else { throw CocoaError(.fileReadTooLarge) }
        shadowMap = map
        guard let surfaces = SurfaceAtlas.shared?.texture(on:gpu) else { throw CocoaError(.fileReadCorruptFile) }
        surfaceTextures = surfaces
        reflectionPipeline = try program("reflectScene","reflectionColor",singleSample:true)
        let fallback = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:1,height:1,mipmapped:false)
        fallback.usage = .shaderRead
        guard let empty = gpu.makeTexture(descriptor:fallback) else { throw CocoaError(.fileReadTooLarge) }
        emptyReflection = empty
        pipeline = try program("project","paint")
        sky = try program("skyVertex","sky")
        rainfall = try program("rainVertex","rainFragment",blend:true)
        let options = MTLDepthStencilDescriptor()
        options.depthCompareFunction = .lessEqual
        options.isDepthWriteEnabled = true
        depth = gpu.makeDepthStencilState(descriptor:options)!
        options.isDepthWriteEnabled = false
        rainDepth = gpu.makeDepthStencilState(descriptor:options)!
        queue = gpu.makeCommandQueue()!
        super.init(frame:.zero,device:gpu)
        colorPixelFormat = .bgra8Unorm
        depthStencilPixelFormat = .depth32Float
        sampleCount = samples
        isPaused = true
        enableSetNeedsDisplay = true
    }
    private func reflectionMap(_ settings: inout RoadReflection, frame: inout Frame, size: V,
                               draws: [(Mesh,MTLBuffer)], scene: Scene, kart: Mesh,
                               gpu: MTLDevice, command: MTLCommandBuffer) -> MTLTexture {
        guard settings.finish.x > 0 else { return emptyReflection }
        let scale = min(0.5,640/max(size.x,size.y))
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
        pen.setVertexBytes(&settings,length:MemoryLayout<RoadReflection>.stride,index:2)
        for (mesh,buffer) in draws where mesh === kart || mesh === scene.course.landscape || mesh === scene.course.roof ||
            mesh === scene.course.runningLights || mesh === scene.course.pausedLights {
            pen.setVertexBuffer(buffer,offset:0,index:0)
            pen.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:mesh.vertices.count)
        }
        pen.endEncoding()
        guard let blit = command.makeBlitCommandEncoder() else { settings.finish.x = 0; return emptyReflection }
        blit.generateMipmaps(for:target.color)
        blit.endEncoding()
        return target.color
    }
    required init(coder: NSCoder) { fatalError("Use init(_:)") }
    override func draw(_ dirtyRect: NSRect) {
        guard let scene, let gpu = device, let pass = currentRenderPassDescriptor,
              let drawable = currentDrawable, let command = queue.makeCommandBuffer() else { return }
        if course !== scene.course {
            buffers.removeAll()
            course = scene.course
        }
        var size = V(Float(drawableSize.width),Float(drawableSize.height))
        var frame = scene.frame(size.x/size.y)
        let kart = scene.vehicle()
        let draws = (scene.staticMeshes+[kart]).compactMap { mesh -> (Mesh,MTLBuffer)? in
            guard !mesh.vertices.isEmpty else { return nil }
            let key = ObjectIdentifier(mesh)
            guard let buffer = buffers[key] ?? gpu.makeBuffer(bytes:mesh.vertices,length:mesh.vertices.count*MemoryLayout<Vertex>.stride,options:.storageModeShared) else { return nil }
            if mesh !== kart { buffers[key] = buffer }
            return (mesh,buffer)
        }
        var shadow = TrackShadow(frame,pixels:shadowMap.width)
        let shadowPass = MTLRenderPassDescriptor()
        shadowPass.depthAttachment.texture = shadowMap
        shadowPass.depthAttachment.loadAction = .clear
        shadowPass.depthAttachment.clearDepth = 1
        shadowPass.depthAttachment.storeAction = .store
        guard let caster = command.makeRenderCommandEncoder(descriptor:shadowPass) else { return }
        if frame.ahead.w == 0 {
            caster.setRenderPipelineState(shadowPipeline)
            caster.setDepthStencilState(depth)
            caster.setDepthBias(0.00020,slopeScale:1.2,clamp:0.001)
            caster.setVertexBytes(&shadow,length:MemoryLayout<TrackShadow>.stride,index:1)
            for (mesh,buffer) in draws where scene.castsShadow(mesh,kart:kart) {
                caster.setVertexBuffer(buffer,offset:0,index:0)
                caster.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:mesh.vertices.count)
            }
        }
        caster.endEncoding()
        var reflection = RoadReflection(frame:frame,track:scene.course.lap.track,camera:scene.camera)
        let mirror = reflectionMap(&reflection,frame:&frame,size:size,draws:draws,scene:scene,kart:kart,gpu:gpu,command:command)
        guard let encoder = command.makeRenderCommandEncoder(descriptor:pass) else { return }
        encoder.setFragmentTexture(shadowMap,index:0)
        encoder.setFragmentTexture(surfaceTextures,index:1)
        encoder.setFragmentTexture(mirror,index:2)
        encoder.setFragmentBytes(&reflection,length:MemoryLayout<RoadReflection>.stride,index:4)
        encoder.setFragmentBytes(&shadow,length:MemoryLayout<TrackShadow>.stride,index:3)
        encoder.setVertexBytes(&frame,length:MemoryLayout<Frame>.stride,index:1)
        encoder.setFragmentBytes(&frame,length:MemoryLayout<Frame>.stride,index:1)
        encoder.setFragmentBytes(&size,length:MemoryLayout<V>.stride,index:2)
        encoder.setRenderPipelineState(sky)
        encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        encoder.setDepthStencilState(depth)
        encoder.setRenderPipelineState(pipeline)
        let colours = scene.pedalColours
        colours.withUnsafeBytes { bytes in
            encoder.setVertexBytes(bytes.baseAddress!,length:bytes.count,index:2)
        }
        for (mesh,buffer) in draws {
            encoder.setVertexBuffer(buffer,offset:0,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:mesh.vertices.count)
        }
        let drops = RainField.drops(frame)
        if !drops.isEmpty, let buffer = gpu.makeBuffer(bytes:drops,length:drops.count*MemoryLayout<Q>.stride,options:.storageModeShared) {
            encoder.setRenderPipelineState(rainfall)
            encoder.setDepthStencilState(rainDepth)
            encoder.setVertexBuffer(buffer,offset:0,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:drops.count)
        }
        encoder.endEncoding()
        command.present(drawable)
        command.commit()
    }
}
