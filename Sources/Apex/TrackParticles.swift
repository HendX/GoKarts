import RacingCore
import simd

/// A snapshot of chassis telemetry. Renderers never step or mutate a Drive.
struct WheelEmission {
    let front, rear, dirt: V
    var velocity: V?
}
extension WheelEmission {
    init(_ drive: Drive) {
        dirt = drive.lap.track.venue.isIndoor || drive.inPitLane ? .zero : drive.looseBySide
        velocity = drive.velocity
        if drive.fourContact {
            let tyres = drive.tyreContacts
            if !tyres[0].inferred {
                let speed = abs(drive.pose.speed)
                func sliding(_ patch: TyreContact) -> Float {
                    // Estimate dissipated power from local slip velocities.
                    // Gate by usage so rolling loss alone cannot produce smoke.
                    let slip = min(1,abs(tan(patch.slip)))
                    let watts = speed*(abs(patch.fx*(patch.ratio ?? 0))+abs(patch.fy)*slip)
                    return clamp((watts-580)/2300)*clamp((patch.usage-0.76)/0.22)
                }
                front = V(sliding(tyres[0]),sliding(tyres[1]))
                rear = V(sliding(tyres[2]),sliding(tyres[3]))
                return
            }
        }
        let sides = DrivingRumble(drive)
        let f = drive.frontTyres, r = drive.rearTyres
        let work = f.lateralScrubWorkPerMetre+r.lateralScrubWorkPerMetre
        let sliding = sides.sliding*clamp((work-0.26)/0.9)*1.8
        let split = f.lateralScrubWorkPerMetre/max(work,0.001)
        front = simd_min(.one,sliding*split+(f.locked ? sides.locked*2.5 : .zero))
        rear = simd_min(.one,sliding*(1-split)+sides.locked*max(drive.brakingSkid,r.locked ? 1:0)*2.5)
    }
}

/// Lives with a viewport so split screen, the garage and replays do not
/// share an emitter. The weather clock stops in pause and resets on restart.
struct TrackParticles {
    struct Sprite { var centerRadius, tint: Q }
    private struct Puff {
        let start, velocity, color: P
        let birth, lifetime, density: Float
        let rubber: Bool
    }
    private var puffs = [Puff]()
    private var last: Float?
    private var seed: UInt32 = 58546
    private mutating func random() -> Float {
        seed = seed &* 1664525 &+ 1013904223
        return Float(seed>>8)/16777216
    }

    mutating func update(_ scene: Scene, frame: Frame) -> [Sprite] {
        guard !scene.showroom && !scene.hero && !scene.circuitPreview && !scene.camera.framesHUD else {
            puffs.removeAll(keepingCapacity:true)
            last = nil
            return []
        }
        let now = scene.weatherTime, dt = now-(last ?? now)
        last = now
        if dt<0 || dt>0.24 { puffs.removeAll(keepingCapacity:true); return [] }
        puffs.removeAll { now-$0.birth >= $0.lifetime }
        if scene.running && dt>0 {
            emit(scene.pose,scene.emission,frame,dt,now)
            for rival in scene.racers where distance_squared(scene.pose.point,rival.pose.point)<1600 {
                let source = rival.cooldown == nil ? rival.dynamics.map(WheelEmission.init) : nil
                guard source != nil || frame.surface.w > 0 else { continue }
                let track = scene.course.lap.track
                let p = rival.pose.point, station = rival.pose.station
                let gradient = track.gradient(at:p,station:station)
                var f = frame
                f.surface = Q(gradient.x,gradient.y,track.height(at:p,station:station),frame.surface.w)
                emit(rival.pose,source,f,dt,now)
            }
        }
        let eye = P(frame.eye.x,frame.eye.y,frame.eye.z)
        let ahead = P(frame.ahead.x,frame.ahead.y,frame.ahead.z)
        return puffs.compactMap { puff -> Sprite? in
            let age = now-puff.birth, t = age/puff.lifetime
            let position = puff.start+puff.velocity*age-up*(puff.rubber ? 4.9*age*age : 0)
            guard dot(position-eye,ahead)>0.25 else { return nil }
            let radius: Float = puff.rubber ? 0.009 : 0.064+0.40*t
            return Sprite(centerRadius:Q(position,radius),tint:Q(puff.color,puff.density*(1-t)*(1-t)))
        }.sorted { dot($0.centerRadius,frame.ahead)>dot($1.centerRadius,frame.ahead) }
    }

    private mutating func emit(_ pose: Pose,_ source: WheelEmission?,_ f: Frame,_ dt: Float,_ now: Float) {
        let rolling = clamp((abs(pose.speed)-2)/14)
        guard rolling>0, source != nil || f.surface.w>0 else { return }
        let axis = ground(pose.forward), wheelSide = cross(axis,up)
        let travel = ground(source?.velocity ?? pose.forward*pose.speed)
        for i in 0..<2 {
            let side = i==0 ? -wheelSide : wheelSide
            let loose = source?.dirt[i] ?? 0
            for axle in 0..<2 {
                let rear = axle==1
                let heat = (rear ? source?.rear[i] : source?.front[i]) ?? 0
                let spray = rear ? rolling*f.surface.w : 0
                let dust = rear ? loose*(1-f.surface.w) : 0
                let slide = heat*(1-f.surface.w)*(1-loose)
                let intensity = max(dust,spray,slide)
                guard intensity>0.035 else { continue }
                let tint = dust==intensity ? P(0.42,0.30,0.16) : spray==intensity ? P(0.45,0.52,0.58) : P(0.40,0.41,0.43)
                let delta = side*f.wheels.x+axis*(rear ? -f.wheels.y:f.wheels.y)
                let z = f.surface.z+dot(delta, P(f.surface.x,f.surface.y,0))
                let start = ground(pose.point,z+0.048)+delta
                let count = Int(dt*95*rolling*sqrt(intensity)+random())
                for _ in 0..<count where puffs.count<420 {
                    let chip = slide>0.35 && random()<0.16
                    let velocity = travel*0.19 + side*(random()*1.24) + up*((0.3+random())*(chip ? 1.9:0.74))
                    let age = random()*dt
                    let origin = start-travel*age
                    let density = (chip ? 0.84 : spray==intensity ? 0.21 : 0.31)*intensity
                    puffs.append(Puff(start:origin,velocity:velocity,color:chip ? P(repeating:0.024) : tint,
                                      birth:now-age,lifetime:chip ? 0.27 : spray==intensity ? 0.43:0.87,density:density,rubber:chip))
                }
            }
        }
    }
}

/// Each segment connects two consecutive contact patches on the same wheel.
/// Store positions in world space, so the marks stay put through camera changes.
struct RubberTrails {
    struct Segment {
        var a, b, c, d: Q
    }
    private var last: Float?
    private var previous = [(a: Q,b: Q)?](repeating:nil,count:4)
    private var writeIndex = 0
    private(set) var strips = [Segment]()

    mutating func update(_ scene: Scene, frame f: Frame) {
        let now = scene.weatherTime
        let dt = now - (last ?? now)
        if dt < 0 { self = RubberTrails() }
        last = now
        if dt == 0 { return }
        let speed = abs(scene.pose.speed)
        guard scene.running, !scene.showroom, !scene.trackside, !scene.hero,
              speed > 1, dt > 0, dt < 0.15, let wheels = scene.emission else {
            previous = Array(repeating:nil,count:4)
            return
        }
        let forward = scene.pose.forward
        let right = -left(forward)
        let track = scene.course.lap.track
        for i in 0..<4 {
            let rear = i >= 2, side = i%2
            let strain = (rear ? wheels.rear : wheels.front)[side]
            let rub = clamp((strain-0.12)*1.21)*(1-wheels.dirt[side])*(1-f.surface.w)
            guard rub > 0.04 else { previous[i] = nil; continue }
            let center = scene.pose.point + forward*(rear ? -f.wheels.y:f.wheels.y) + right*(side==0 ? -f.wheels.x:f.wheels.x)
            let angle: Float = rear ? 0 : scene.motion.roadAngle
            let half: Float = scene.model == .formula ? (rear ? 0.19:0.15) : (rear ? 0.105:0.082)
            let across = (right*cosf(angle)+forward*sinf(angle))*half
            func edge(_ p: V) -> Q {
                Q(p.x,p.y,track.height(at:p,station:scene.pose.station)+0.005,rub)
            }
            let a = edge(center-across), b = edge(center+across)
            if let old = previous[i] {
                let delta = length(V(a.x-old.a.x,a.y-old.a.y))
                if delta < 0.045 { continue }
                if delta < dt*speed*2 + 0.48 {
                    let mark = Segment(a:old.a,b:old.b,c:b,d:a)
                    if strips.count < 1536 { strips.append(mark) }
                    else { strips[writeIndex] = mark; writeIndex = (writeIndex+1)%1536 }
                }
            }
            previous[i] = (a,b)
        }
    }
}
