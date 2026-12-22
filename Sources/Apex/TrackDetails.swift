import RacingCore
import Foundation
import simd

extension Mesh {
    // Place the finish in the same station coordinates as the review chart.
    func drillMarkers(_ run: CornerRun) {
        let track = run.lap.track
        let station = track.section(run.start+run.length)
        place(station.point,station.forward)
        if track.deckRoute != nil { origin.z = track.height(at:station.point,station:run.start+run.length) }
        let half = track.width/2
        let w = half/12
        for x in -12..<12 {
            for y in 0..<2 {
                let a = P(Float(x)*w,Float(y)*w,0.018)
                let dx = P(w,0,0), dy = P(0,w,0)
                quad(a,a+dx,a+dx+dy,a+dy,(x+y).isMultiple(of:2) ? white : ink)
            }
        }
        for side: Float in [-1,1] {
            let x = side*track.wallOffset
            box(P(x,0,1.39),P(0.12,0.15,1.59),ink)
            box(P(x,-0.08,1.39),P(0.075,0.035,1.59),cyan)
            box(P(x,0,2.19),P(0.34,0.16,0.19),cyan)
        }
        let apex = track.section(run.start+run.apex)
        place(apex.across(run.turn.sign*track.barrierOffset(at:run.start+run.apex,side:run.turn.sign)),apex.forward)
        if track.deckRoute != nil { origin.z = track.height(at:V(origin.x,origin.y),station:run.start+run.apex) }
        box(P(0,0,0.96),P(0.08,0.08,0.76),lime)
        box(P(0,0,1.39),P(0.96,0.1,0.43),ink)
        word("APEX",P(0,-0.056,1.37),0.24,lime)
        place()
    }

    func dockDetails() {
        // Keep directional cues on the perimeter, with a warmer stripe
        // at the shutter end of the building and cyan across the back.
        let indigo = rgb(0x5f51de), frame = rgb(0x394264)
        box(P(0,25,10),P(129,81,0.2),rgb(0x101331))
        for y in stride(from:-10,through:60,by:10) {
            let y = Float(y)
            box(P(0,y,7.8),P(128,0.22,0.22),frame)
            for x in stride(from:-64,to:64,by:4) {
                let p = P(Float(x),y,7.88)
                tube(p,p+P(2,0,1.92),0.055,frame,5)
                tube(p+P(2,0,1.92),p+P(4,0,0),0.055,frame,5)
            }
            box(P(0,y,7.65),P(127,0.08,0.04),indigo)
        }
        for direction in [V(1,0),V(-1,0),V(0,1),V(0,-1)] {
            let side = direction.x != 0
            let half = side ? 40 : 64
            let tint = direction.y < 0 ? rgb(0xff9051) : cyan
            place(V(0,25)+direction*(side ? 63.3 : 39.3),direction)
            for i in stride(from:-half,to:half,by:8) {
                let x = Float(i+4)
                box(P(x,0,2.43),P(7.8,0.29,4.86),ink)
                box(P(x,-0.18,2.29),P(6.8,0.13,4.55),frame)
                for j in 1...15 {
                    box(P(x,-0.26,Float(j)*0.29),P(6.8,0.06,0.034),rubber)
                }
                box(P(x-3.75,-0.24,4.7),P(0.35,0.48,9.4),frame)
                box(P(x-3.75,-0.49,2.3),P(0.085,0.05,4.6),tint)
                box(P(x,-0.36,4.58),P(6.9,0.09,0.13),tint)
                box(P(x,0,7.45),P(7.7,0.27,2.22),rgb(0x5874a2))
                for j in -3...3 {
                    box(P(x+Float(j),-0.21,7.45),P(0.065,0.19,2.32),ink)
                }
                if i.isMultiple(of:24) {
                    box(P(x,-0.45,3.18),P(7.1,0.13,1.74),indigo)
                    word("DOCK 12",P(x,-0.54,3.11),1.04,white)
                }
            }
        }
        place()
    }

    func grandstandDetail(_ base: P, block: Int) {
        let rail = rgb(0xbcc8ce)
        for x: Float in [0,5.65] {
            box(base+P(x,0,1.36+x*0.46),P(0.06,5,0.09),rail)
        }
        box(base+P(-0.92,0,6.69),P(0.19,5.02,0.44),ink)
        box(base+P(-1.03,0,6.56),P(0.04,5.02,0.06),lime)
        for row in 0...5 {
            let x = Float(row)
            for col in 0...7 {
                let y = Float(col)*0.6-2.1
                let pos = base+P(x,y,1.02+x*0.47)
                box(pos+P(0.27,0,0.24),P(0.095,0.52,0.52),row.isMultiple(of:2) ? red : steel)
                let index = (block*19+row*27+col*31)%17
                if index < 4 { continue }
                let tint = [ink,cyan,red,white,steel,rgb(0x355382),rgb(0xea8645)][index%7]
                let skin = [rgb(0xc39271),rgb(0x97634d),rgb(0xebbb95)][index%3]
                let shoulder = pos+P(0,0,0.51)
                tube(pos,shoulder,0.15,tint,6,end:0.194)
                tube(shoulder,shoulder+up*0.22,0.116,skin,7,end:0.105)
                tube(shoulder+up*0.19,shoulder+up*0.27,0.119,index%3 == 0 ? red : ink,7,end:0.082)
                for side: Float in [-1,1] {
                    tube(shoulder+P(0,side*0.15,-0.025),pos+P(-0.26,side*0.14,0.21),0.054,tint,5)
                    tube(pos+P(0,side*0.1,0.08),pos+P(-0.38,side*0.105,0.06),0.084,ink,5)
                }
            }
        }
    }
}
