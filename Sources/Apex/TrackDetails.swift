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
        word("EMU KARTS",P(0,-0.056,1.37),0.13,lime)
        place()
    }

    /// Five metre bays. Local +X points up the terrace, away from the track.
    func coveredStand(blocks: Int, deck: P, riser: P) {
        for block in 0..<blocks {
            let base = P(0,Float(block)*5-2.5*Float(blocks-1),0)
            for row in 0...5 {
                let h: Float = 0.86+Float(row)*0.47
                box(base+P(Float(row),0,h-0.10),P(1,5,0.18),deck,12)
                box(base+P(Float(row)-0.49,0,h-0.33),P(0.05,5,0.48),riser,12)
            }
            for x: Float in [0,5.7] {
                box(base+P(x,-2.47,3.32),P(0.15,0.16,6.88),steel,12)
            }
            box(base+P(2.61,0,6.84),P(7.41,5,0.18),deck,12)
            // Diagonal stringer below the stepped floor. Close the
            // open end of the final bay with the same roof supports.
            tube(base+P(0,-2.46,0.65),base+P(5.7,-2.46,3.31),0.089,riser,6)
            if block == blocks-1 {
                for x: Float in [0,5.7] {
                    box(base+P(x,2.47,3.32),P(0.15,0.16,6.88),steel,12)
                }
            }
            grandstandDetail(base,block:block)
        }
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
