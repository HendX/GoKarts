import SwiftUI
import RacingCore
import simd

/// One indication per occupied side. Project both bumpers onto all four
/// separating axes so the front and rear have to overlap at the SAME time.
struct SideTraffic {
    struct Signal: Equatable {
        let urgent: Bool
        let along: Float
    }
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
        // A queue in front or a following kart is not side traffic.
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
        let signal = Signal(urgent:urgent,along:along)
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
            let sides = traffic
            HStack {
                if let signal = sides.port { marker(signal,left:true) }
                Spacer(minLength:0)
                if let signal = sides.starboard { marker(signal,left:false) }
            }
            .padding(.horizontal,scale*22)
            .frame(maxWidth:scale*1440)
            .environment(\.layoutDirection,.leftToRight)
            .allowsHitTesting(false)
        }
    }
    private var traffic: SideTraffic {
        var result = SideTraffic()
        for car in scene.racers {
            result.consider(car.pose,velocity:car.dynamics?.velocity ?? car.pose.forward*car.pose.speed,
                            from:scene.pose,travelling:velocity,vehicle:scene.model,track:scene.course.lap.track)
        }
        return result
    }
    private func marker(_ signal: SideTraffic.Signal,left: Bool) -> some View {
        // Position and count convey direction and urgency without colour.
        Image(systemName:signal.urgent ? "chevron.\(left ? "left":"right").2" : "chevron.\(left ? "left":"right")")
            .font(.system(size:24*scale,weight:.black))
            .foregroundStyle(signal.urgent ? Color.orange : Color.white)
            .frame(width:48*scale,height:42*scale)
            .background(Color.black.opacity(0.78),in:RoundedRectangle(cornerRadius:5*scale))
            .offset(y:-CGFloat(clamp(signal.along,-2,2))*scale*16)
            .accessibilityLabel((signal.urgent ? "Close kart" : "Kart alongside") + (left ? " on left":" on right"))
    }
}
