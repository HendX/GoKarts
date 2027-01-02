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
    enum Target: Equatable { case position(Int), radius, width, insert }
    let tangent, edge, normal, incoming: V
    let cutFactor: Float
    let insertion: V?

    init(_ layout: TrackDocument.Layout, _ index: Int) {
        let turns = layout.turns, n = turns.count
        let current = turns[index]
        // The edge joining the last and first intersections owns the beam.
        insertion = index+1 < n && n < 64 ? (current.point+turns[index+1].point)/2 : nil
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
        if let insertion { choices.append((.insert,gap(insertion))) }
        choices += [(.radius,gap(tangent)),(.width,gap(edge))]
        return choices.filter { $0.1 <= 13 }.min { $0.1 < $1.1 }?.0
    }
}

extension TrackDocument.Layout {
    // Only rename the editor's sequential placeholders. User labels can
    // intentionally group several tangent intersections into one bend.
    mutating func renumberSketch() {
        for i in turns.indices { turns[i].name = "Turn "+String(i+1) }
    }
    var hasSketchLabels: Bool {
        turns.indices.allSatisfy { turns[$0].name == "Turn "+String($0+1) }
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
        case .insert:
            guard let anchor = h.insertion else { return original }
            var p = anchor+d
            if snap { p = (p*4).rounded(.toNearestOrAwayFromZero)/4 }
            let used = Set(original.turns.map(\.id))
            var number = original.turns.count+1
            while used.contains("turn-"+String(number)) { number += 1 }
            next.turns.insert(.init(id:"turn-"+String(number),name:"Turn "+String(number),
                                    x:p.x,y:p.y,radius:original.turns[selected].radius),at:selected+1)
            if original.hasSketchLabels { next.renumberSketch() }
        case .radius:
            next.turns[selected].radius = quantize(original.turns[selected].radius-dot(d,h.incoming)/h.cutFactor,from:original.turns[selected].radius)
        case .width:
            next.width = quantize(original.width+2*dot(d,h.normal),from:original.width)
        }
        return next
    }
}

// An open path has no playable representation. Keep it out of the document
// and its undo stack until the ordinary fillet compiler accepts the closure.
struct IndoorSketch {
    var points = [V]()
    var name = "New circuit"
    var radius: Float = 12
    let id = "hall-"+UUID().uuidString.lowercased()

    struct Grid {
        let size: CGSize
        var scale: CGFloat { min(size.width/144,size.height/88) }
        func screen(_ p: V) -> CGPoint {
            CGPoint(x:size.width/2+CGFloat(p.x)*scale,y:size.height*0.75-CGFloat(p.y)*scale)
        }
        func snap(_ p: CGPoint) -> V {
            let origin = screen(.zero)
            return V(Float((p.x-origin.x)/scale).rounded(),Float((origin.y-p.y)/scale).rounded())
        }
    }

    mutating func place(_ position: CGPoint, size: CGSize) {
        guard points.count < 64, size.width > 0, size.height > 0 else { return }
        var p = Grid(size:size).snap(position)
        if points.isEmpty || abs(p.y) <= 2 { p.y = 0 }
        if points.isEmpty && p.x <= 0 { return }
        if points.last != p { points.append(p) }
    }

    func closed() throws -> TrackDocument {
        let turns = points.enumerated().map { i,p in
            TrackDocument.Turn(id:"t-\(i+1)",name:"Turn \(i+1)",x:p.x,y:p.y,radius:radius)
        }
        let layout = TrackDocument.Layout(id:"standard",name:"Standard",width:7,turns:turns)
        let doc = TrackDocument(schemaVersion:1,contentVersion:1,id:id,profile:"indoor.fillet.v1",
                                units:"metres",provenance:"fictional",name:name,layouts:[layout])
        _ = try doc.compile(layout:layout.id)
        return doc
    }
}

/// Drag only authored anchors. The lane builder owns interpolated samples,
/// approach openings and the stop rail. Never persist screen coordinates.
struct PitHandles {
    let frame: KartSiteFrame
    let points: [V]
    let returning, reversed: Bool

    init?(_ track: Circuit, returning: Bool) {
        guard let split = track.splitAccess, let frame = track.siteFrame else { return nil }
        self.frame = frame
        self.returning = returning
        reversed = track.isReversed
        points = split[returning:returning,reversed:reversed].map(frame.point)
    }

    func nearest(_ p: CGPoint, project: (V) -> CGPoint) -> Int? {
        var best: Int?, limit: CGFloat = 12
        for i in points.indices {
            let q = project(points[i])
            let distance = hypot(q.x-p.x,q.y-p.y)
            if distance <= limit { best = i; limit = distance }
        }
        return best
    }

    func moved(_ input: TrackDocument.SplitAccess, index: Int, delta: V) throws -> TrackDocument.SplitAccess {
        guard points.indices.contains(index), length(delta) <= 10 else {
            throw TrackDocument.Issue("Move one point at most 10 m at a time")
        }
        var trial = points
        trial[index] += delta
        for i in max(0,index-1)...min(index+1,trial.count-1) {
            if i > 0 && distance(trial[i],trial[i-1]) < 0.03 {
                throw TrackDocument.Issue("Keep pit points at least 3 cm apart")
            }
            if i > 0 && i+1 < trial.count &&
                dot(normalize(trial[i]-trial[i-1]),normalize(trial[i+1]-trial[i])) < -0.5 {
                throw TrackDocument.Issue("Avoid folding the pit lane back over itself")
            }
        }
        var output = input
        let local = delta.x*frame.direction-delta.y*left(frame.direction)
        output[returning:returning,reversed:reversed][index] += local/(frame.scale*length_squared(frame.direction))
        return output
    }
}
