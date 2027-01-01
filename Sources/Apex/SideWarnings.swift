import SwiftUI
import RacingCore
import simd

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
