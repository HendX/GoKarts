import SwiftUI
import RacingCore
import simd

/// Compare each tyre against a centred driver under the same cornering
/// forces. Colour describes the direction of load transfer, not lap time.
struct TyreHighlight {
    let share, baseline: Float
    var change: Float { share-baseline }
    var neutral: Bool { abs(change) < 0.001 }
    var strength: Float { neutral ? 0 : clamp(abs(change)/0.04) }
    var pigment: P { neutral ? steel : change < 0 ? cyan : rgb(0xffac42) }
    var color: Color {
        let p = pigment
        return neutral ? .white : Color(red:Double(p.x),green:Double(p.y),blue:Double(p.z))
    }
    var label: String { neutral ? "Neutral" : change < 0 ? "Lighter" : "Heavier" }
    var loadText: String {
        if neutral { return String(format:"%.1f%%",share*100) }
        return String(format:"%.1f → %.1f%%",baseline*100,share*100)
    }
}

extension LeanReading {
    func tyre(left: Bool) -> TyreHighlight {
        TyreHighlight(share:left ? 1-rear : rear,baseline:left ? 1-neutral : neutral)
    }
}

enum KartRear {
    static let radius: Float = 0.155
    static let halfTrack: Float = 0.57
    static let longitudinal: Float = -0.53
    static func lift(_ load: Float) -> Float { 0.027*clamp((0.08-load)/0.08) }
}

struct TyreCallouts: View {
    let scene: Scene
    let reading: LeanReading

    // Project the crown of the slick using the renderer’s camera, including
    // camera lag, braking pitch and the small lift of an unloaded rear.
    func anchor(left: Bool, size: CGSize) -> CGPoint {
        let f = scene.frame(Float(size.width/max(1,size.height)))
        let side: Float = left ? -1 : 1
        let forward = ground(scene.pose.forward)
        let right = cross(forward,up)
        let crown = 2*KartRear.radius+KartRear.lift(reading.tyre(left:left).share)+scene.motion.vibration
        let point = ground(scene.pose.point,crown)+forward*KartRear.longitudinal+right*(side*KartRear.halfTrack)
        let offset = Q(point,1)-Q(f.eye.x,f.eye.y,f.eye.z,1)
        let scale = Float(size.height)*0.5*f.eye.w/max(0.035,dot(offset,f.ahead))
        return CGPoint(x:size.width/2+CGFloat(scale*dot(offset,f.right)),
                       y:size.height/2-CGFloat(scale*dot(offset,f.above)))
    }

    var body: some View {
        GeometryReader { g in
            ForEach([true,false],id:\.self) { left in
                let tyre = reading.tyre(left:left)
                let point = anchor(left:left,size:g.size)
                let x = max(68,min(g.size.width-68,point.x))
                let y = point.y-62
                Path { p in
                    p.move(to:CGPoint(x:x,y:y+19))
                    p.addLine(to:point)
                }.stroke(tyre.color,lineWidth:1.5).shadow(color:.black,radius:1)
                Circle().fill(tyre.color).frame(width:8,height:8)
                    .overlay(Circle().stroke(Color.base,lineWidth:1.5)).position(point)
                VStack(spacing:3) {
                    HStack(spacing:4) {
                        Text(left ? "L" : "R").foregroundStyle(Color.muted)
                        if !tyre.neutral { Image(systemName:tyre.change < 0 ? "arrow.down" : "arrow.up") }
                        Text(tyre.label)
                    }.font(.system(size:12,weight:.bold)).foregroundStyle(tyre.color)
                    Text(tyre.loadText).font(.system(size:12,weight:.semibold)).monospacedDigit()
                }.frame(width:112,height:45)
                    .background(Color.base.opacity(0.94),in:RoundedRectangle(cornerRadius:9))
                    .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(tyre.color.opacity(0.75)))
                    .position(x:x,y:y)
            }
        }.allowsHitTesting(false)
    }
}
