// Authoring coordinates are metres. Viewport and gesture state are never
// encoded in a track or copied to another layout.
import Foundation
import simd
@testable import RacingCore

struct PlanViewport {
    let center: V
    let size: CGSize
    let scale: Float

    init(_ track: Circuit, size: CGSize) {
        self.size = size
        center = track.mapCenter
        scale = max(0.01,min(Float(size.width-64)/(track.mapSpan.x+12),
                             Float(size.height-64)/(track.mapSpan.y+12)))
    }

    func screen(_ p: V) -> CGPoint {
        let d = (p-center)*scale
        return CGPoint(x:size.width/2+CGFloat(d.x),y:size.height/2-CGFloat(d.y))
    }

    func metres(_ translation: CGSize) -> V {
        V(Float(translation.width),-Float(translation.height))/scale
    }
}

struct FilletHandles {
    enum Target: Equatable { case position(Int), radius, width }
    let tangent, edge, normal, incoming: V
    let cutFactor: Float

    init(_ layout: TrackDocument.Layout, _ index: Int) {
        let turns = layout.turns, n = turns.count
        let current = turns[index]
        incoming = normalize(current.point-turns[(index+n-1)%n].point)
        let outgoing = normalize(turns[(index+1)%n].point-current.point)
        cutFactor = tan(acos(max(-1,min(1,dot(incoming,outgoing))))/2)
        tangent = current.point-incoming*(current.radius*cutFactor)
        let side = V(-incoming.y,incoming.x)
        normal = dot(side,outgoing) > 0 ? -side : side
        edge = tangent+normal*(layout.width/2)
    }

    func target(at p: CGPoint, in view: PlanViewport, layout: TrackDocument.Layout) -> Target? {
        func gap(_ v: V) -> CGFloat {
            let q = view.screen(v)
            return hypot(p.x-q.x,p.y-q.y)
        }
        var choices: [(Target,CGFloat)] = layout.turns.enumerated().map { (.position($0.offset),gap($0.element.point)) }
        choices += [(.radius,gap(tangent)),(.width,gap(edge))]
        return choices.filter { $0.1 <= 13 }.min { $0.1 < $1.1 }?.0
    }
}

struct FilletDrag {
    let original: TrackDocument.Layout
    let selected: Int
    let target: FilletHandles.Target
    let viewport: PlanViewport
    let snap: Bool

    // Base every update on the initial pointer and tangent. Re-fitting the
    // viewport or accumulating rounded deltas here makes a corner drift.
    func preview(_ translation: CGSize) -> TrackDocument.Layout {
        var next = original
        let d = viewport.metres(translation)
        let h = FilletHandles(original,selected)
        func quantize(_ v: Float, from base: Float) -> Float {
            guard snap else { return v }
            return abs(v-base) < 0.0001 ? base : (v*4).rounded()/4
        }
        switch target {
        case .position(let i):
            next.turns[i].x = quantize(original.turns[i].x+d.x,from:original.turns[i].x)
            if i != 0 && i != original.turns.count-1 {
                next.turns[i].y = quantize(original.turns[i].y+d.y,from:original.turns[i].y)
            }
        case .radius:
            next.turns[selected].radius = quantize(original.turns[selected].radius-dot(d,h.incoming)/h.cutFactor,from:original.turns[selected].radius)
        case .width:
            next.width = quantize(original.width+2*dot(d,h.normal),from:original.width)
        }
        return next
    }
}
