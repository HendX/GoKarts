import SwiftUI
import RacingCore
import simd

/// Common, metre-scaled drawing for the planned lines and recorded attempts.
struct CornerChart {
    let track: Circuit
    let turn: Corner
    let positions: [Float]
    let origin: V
    let forward: V
    let scale: Float
    let offset: V

    init(_ track: Circuit,_ turn: Corner, start: Float, end: Float, size: CGSize) {
        self.track = track
        self.turn = turn
        let center = track.section(turn.apex)
        origin = center.point
        forward = center.forward
        positions = (0...180).map { lerp(start,end,Float($0)/180) }
        let points = positions.map { station -> V in
            let d = track.section(station).point-center.point
            return V(dot(d,center.forward),-dot(d,left(center.forward)))
        }
        let pad = V(repeating:track.width*0.61)
        let low = points.reduce(points[0],simd_min)-pad
        let high = points.reduce(points[0],simd_max)+pad
        scale = max(0.01,min((Float(size.width)-64)/(high.x-low.x),(Float(size.height)-62)/(high.y-low.y)))
        offset = V(Float(size.width),Float(size.height))/2-(high+low)*(scale/2)
    }

    func xy(_ point: V) -> CGPoint {
        let d = point-origin
        let p = V(dot(d,forward),-dot(d,left(forward)))*scale+offset
        return CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))
    }

    func road(_ ctx: inout GraphicsContext,_ size: CGSize) {
        var grid = Path()
        let step = CGFloat(max(22,min(55,scale*3)))
        for x in stride(from:CGFloat(0),to:size.width,by:step) {
            grid.move(to:CGPoint(x:x,y:0)); grid.addLine(to:CGPoint(x:x,y:size.height))
        }
        for y in stride(from:CGFloat(0),to:size.height,by:step) {
            grid.move(to:CGPoint(x:0,y:y)); grid.addLine(to:CGPoint(x:size.width,y:y))
        }
        ctx.stroke(grid,with:.color(.white.opacity(0.048)),lineWidth:0.75)
        var road = Path()
        let sections = positions.map(track.section)
        road.addLines(sections.map { xy($0.point) })
        let width = CGFloat(track.width*scale)
        for (extra,color) in [(CGFloat(12),Color.black.opacity(0.26)),(4,Color.muted.opacity(0.72)),(0,Color(red:0.17,green:0.19,blue:0.22))] {
            ctx.stroke(road,with:.color(color),style:StrokeStyle(lineWidth:width+extra,lineJoin:.round))
        }
        ctx.stroke(road,with:.color(.white.opacity(0.24)),style:StrokeStyle(lineWidth:1,dash:[5,7]))
        var edge = Path()
        edge.addLines(positions.filter { $0 >= turn.start && $0 <= turn.end }.map { xy(track.section($0).across(turn.sign*track.width*0.5)) })
        ctx.stroke(edge,with:.color(.stop),lineWidth:6)
        ctx.stroke(edge,with:.color(.white),style:StrokeStyle(lineWidth:6,dash:[11,11]))
        for s in [sections[0],sections.last!] {
            var gate = Path()
            gate.addLines([xy(s.across(-track.width/2)),xy(s.across(track.width/2))])
            ctx.stroke(gate,with:.color(.white.opacity(0.6)),style:StrokeStyle(lineWidth:2,dash:[3,4]))
        }
    }
    func cursor(_ ctx: inout GraphicsContext,_ point: V,_ color: Color, radius: CGFloat = 6) {
        let p = xy(point)
        let dot = Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius))
        ctx.stroke(dot,with:.color(color.opacity(0.18)),lineWidth:11)
        ctx.fill(dot,with:.color(color))
        ctx.stroke(dot,with:.color(.base),lineWidth:2)
    }
}
