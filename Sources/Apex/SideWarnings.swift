import SwiftUI
import RacingCore
import simd

/// Retain the most urgent overlap on each side and track rear bearings. Project both bumpers onto all four
/// separating axes so the front and rear have to overlap at the SAME time.
struct SideTraffic {
    struct Signal: Equatable {
        let urgent: Bool
        let along, lateral: Float
        var opacity: Float = 1
        var range: Float { hypot(along,lateral) }
        var bearing: Float { atan2(-along,-lateral) }
        var proximity: Float { clamp((6.5-range)/5) }
        var colour: V { V(clamp(2*proximity),clamp(2-2*proximity)) }
        func location(half: V) -> V {
            let ray = V(-lateral,-along)
            let t = 1/max(abs(ray.x)/half.x,abs(ray.y)/half.y,0.001)
            return V(ray.x*t,max(-half.y*0.42,ray.y*t))
        }
    }
    /// Aim from the rear eye point. Keep the rival while it is still in
    /// reach so two close karts exchanging places cannot flick the view.
    static func checkTarget(_ rivals: [RaceEntry],from car: Pose,track: Circuit,retain: Int?) -> (number:Int,angle:Float)? {
        var best: (number:Int,angle:Float)?
        var limit: Float = 49
        for rival in rivals where !rival.returned && rival.dynamics?.inPitLane != true {
            let offset = rival.pose.point-car.point
            let range = length_squared(offset)
            let behind = -dot(offset,car.forward)
            guard behind >= -0.2, range > 0.1, range < (rival.number == retain ? 64 : limit),
                  abs(track.delta(car.station,rival.pose.station)) < 9 else { continue }
            if track.deckRoute != nil && abs(track.height(at:car.point,station:car.station)-track.height(at:rival.pose.point,station:rival.pose.station)) > 1.25 { continue }
            let angle = clamp(atan2(dot(offset,left(car.forward)),max(0.2,behind-0.65)),-1.45,1.45)
            best = (rival.number,angle)
            if rival.number == retain { break }
            limit = range
        }
        return best
    }

    static func sense(_ rivals: [RaceEntry],from car: Pose,velocity: V,vehicle: Vehicle,track: Circuit) -> SideTraffic {
        var result = SideTraffic()
        for peer in rivals where !peer.returned && peer.dynamics?.inPitLane != true {
            result.consider(peer.pose,velocity:peer.dynamics?.velocity ?? peer.pose.forward*peer.pose.speed,
                            from:car,travelling:velocity,vehicle:vehicle,track:track)
        }
        return result
    }
    private var trailing: [Signal] = []

    /// Reserve actual marker space in the current viewport. A second kart
    /// on the same bearing must not obscure the nearer or more urgent one.
    func signals(half: V, scale: Float = 1) -> [Signal] {
        var candidates = trailing
        if let port { candidates.append(port) }
        if let starboard { candidates.append(starboard) }
        candidates.sort {
            if $0.urgent != $1.urgent { return $0.urgent }
            if $0.range != $1.range { return $0.range < $1.range }
            return $0.bearing < $1.bearing
        }
        var visible: [Signal] = []
        let spacing = 48*scale
        // Fade in screen space rather than smoothing bearings over time.
        // Close threats remain current even when frames are dropped.
        for var signal in candidates {
            let point = signal.location(half:half)
            var reveal = clamp((7-signal.range)/0.85)
            for prior in visible {
                let gap = distance(prior.location(half:half),point)
                reveal = min(reveal,clamp((gap-spacing)/(24*scale)))
            }
            guard reveal > 0 else { continue }
            signal.opacity = reveal*reveal*(3-2*reveal)
            visible.append(signal)
        }
        return visible
    }
    private(set) var rear: Signal?
    private(set) var port: Signal?, starboard: Signal?
    mutating func consider(_ other: Pose, velocity: V, from car: Pose, travelling: V,
                           vehicle: Vehicle, track: Circuit) {
        let offset = other.point-car.point
        guard length_squared(offset)<49, abs(track.delta(car.station,other.station))<9 else { return }
        if track.deckRoute != nil,
           abs(track.height(at:car.point,station:car.station)-track.height(at:other.point,station:other.station)) > 1.25 { return }
        let a = car.forward, b = other.forward, n = left(a), m = left(b)
        let size = vehicle.contactHalfSize
        let lateral = dot(offset,n), along = dot(offset,a)
        let candidate = Signal(urgent:false,along:along,lateral:lateral)
        if along < 0 {
            trailing.append(candidate)
            if candidate.range < rear?.range ?? .infinity { rear = candidate }
        }
        // Keep swept side contact separate from following traffic.
        guard abs(lateral)>size.y, abs(lateral)<size.y*2+2.25,
              abs(along)<size.x*2+1.25 else { return }
        let relative = velocity-travelling
        var enter: Float = 0, leave: Float = 0.45
        for axis in [a,n,b,m] {
            let r = size.x*(abs(dot(a,axis))+abs(dot(b,axis))) +
                    size.y*(abs(dot(n,axis))+abs(dot(m,axis))) + 0.16
            let p = dot(offset,axis), v = dot(relative,axis)
            if abs(v)<0.001 {
                if abs(p)>r { leave = -1; break }
            } else {
                let start = (-r-p)/v, end = (r-p)/v
                enter = max(enter,min(start,end))
                leave = min(leave,max(start,end))
                if leave<enter { break }
            }
        }
        let urgent = enter <= leave
        // Outside the short swept window show only genuine overlap.
        let end = size.x*(1+abs(dot(a,b)))+size.y*abs(dot(a,m))
        guard urgent || (abs(along)<end && abs(lateral)<2*size.y+1.35) else { return }
        let prior = lateral>0 ? port:starboard
        if let prior, prior.urgent != urgent ? prior.urgent : abs(prior.along)<=abs(along) { return }
        let signal = Signal(urgent:urgent,along:along,lateral:lateral)
        if lateral>0 { port = signal } else { starboard = signal }
    }
}

struct SideWarnings: View {
    let scene: Scene
    let velocity: V
    let scale: CGFloat

    var body: some View {
        if scene.running && !scene.lookingBack && !scene.trackside &&
            (scene.camera == .driver || scene.camera == .balance) && !scene.racers.isEmpty {
            let traffic = SideTraffic.sense(scene.racers,from:scene.pose,velocity:velocity,
                                            vehicle:scene.model,track:scene.course.lap.track)
            GeometryReader { box in
                let half = V(Float(max(1,box.size.width/2-30*scale)),Float(max(1,box.size.height/2-36*scale)))
                let signals = traffic.signals(half:half,scale:Float(scale))
                ForEach(signals.indices,id:\.self) { i in marker(signals[i],in:box.size,half:half) }
            }
            .environment(\.layoutDirection,.leftToRight)
            .allowsHitTesting(false)
        }
    }
    private func marker(_ signal: SideTraffic.Signal,in size: CGSize,half: V) -> some View {
        let x = CGFloat(-signal.lateral)
        // Intersect the bearing with the HUD perimeter, leaving the top clear.
        let p = signal.location(half:half)
        let direction = abs(x)<0.55 ? "behind" : x<0 ? "on left" : "on right"
        let colour = Color(red:Double(signal.colour.x),green:Double(signal.colour.y),blue:0.08)
        return Image(systemName:"chevron.right")
            .font(.system(size:(20+CGFloat(signal.proximity)*8)*scale,weight:.black))
            .foregroundStyle(colour)
            .rotationEffect(.radians(Double(signal.bearing)))
            .frame(width:42*scale,height:42*scale)
            .background(Color.black.opacity(0.74),in:Circle())
            .opacity(Double(signal.opacity))
            .position(x:size.width/2+CGFloat(p.x),y:size.height/2+CGFloat(p.y))
            .accessibilityLabel("Kart "+direction)
            .accessibilityValue(String(format:"%.1f m",signal.range))
    }
}
