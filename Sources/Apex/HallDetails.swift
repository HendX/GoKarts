import RacingCore
import Foundation
import simd

extension Mesh {
    /// Wall-local door set, with a rebated frame, wired-glass vision panel,
    /// kick plate and a crash bar mounted clear of the door face.
    func serviceDoor(_ x: Float) {
        box(P(x,-0.15,1.10),P(1.16,0.10,2.20),ink)
        box(P(x,-0.21,1.07),P(1.02,0.06,2.10),rgb(0x56615d),13)
        box(P(x+0.15,-0.251,1.67),P(0.34,0.027,0.54),graphite)
        box(P(x+0.15,-0.270,1.67),P(0.28,0.018,0.47),rgb(0x91a6aa))
        box(P(x,-0.248,0.18),P(0.99,0.018,0.32),rgb(0x909593),12)
        for side: Float in [-1,1] {
            box(P(x+side*0.33,-0.285,1.02),P(0.08,0.08,0.11),graphite)
        }
        tube(P(x-0.35,-0.34,1.02),P(x+0.35,-0.34,1.02),0.024,steel,10,material:12)
    }

    // Camera-dependent shell. The roof lifts off for the circuit view.
    func hindmarshHall(_ track: Circuit) {
        let beam = rgb(0x743e38)
        // Hose reel and extinguisher beside the painted finish beam.
        place(V(0,-3.69),V(0,-1))
        let reel = P(0,-0.02,2.32)
        tube(reel,reel+P(0,-0.18,0),0.32,beam,18)
        tube(reel+P(0,-0.18,0),reel+P(0,-0.21,0),0.27,red,18)
        tube(reel+P(0,-0.21,0),reel+P(0,-0.23,0),0.135,rgb(0xe6dfce),12)
        tube(P(-0.23,-0.09,2.29),P(-0.23,-0.09,1.22),0.024,ink,6)
        if let extinguisher = PaddockMeshes.extinguisher {
            appendRigidBody(extinguisher,at:P(-0.47,-0.13,0.31))
        } else {
            tube(P(-0.47,-0.13,0.31),P(-0.47,-0.13,0.88),0.101,rgb(0xbf322d),12)
            box(P(-0.47,-0.13,0.93),P(0.13,0.1,0.07),steel)
            box(P(-0.47,-0.236,0.71),P(0.1,0.02,0.09),white)
        }

        place()

        // Parked red maintenance lift beyond the infield tyre island.
        let bay = track.section(track.corners[9].apex)
        place(bay.across(track.wallOffset+3.4),bay.forward)
        if let lift = PaddockMeshes.scissorLift {
            appendRigidBody(lift)
        } else {
            for x: Float in [-0.68,0.68] {
                for y: Float in [-0.9,0.9] {
                    tube(P(x-0.075,y,0.24),P(x+0.075,y,0.24),0.24,rubber,10)
                }
            }
            let equipment = rgb(0xb5332a)
            box(P(0,0,0.54),P(1.31,2.66,0.64),equipment)
            for x: Float in [-0.45,0.45] {
                tube(P(x,-0.93,0.84),P(x,0.93,1.42),0.07,steel,6)
                tube(P(x,0.93,0.84),P(x,-0.93,1.42),0.07,steel,6)
                for y: Float in [-1.32,0,1.32] {
                    box(P(x,y,1.94),P(0.065,0.065,0.91),equipment)
                }
                box(P(x,0,2.4),P(0.065,2.7,0.065),equipment)
            }
            box(P(0,0,1.46),P(1.23,2.91,0.14),equipment)
        }
        place()

        // The covered equipment and protected column form a recognisable
        // inside landmark in the sweeping right after the back straight.
        let turn = track.corners[10], s = track.section(turn.apex)
        place(s.across(turn.sign*(track.wallOffset+2.25)),s.forward)
        for x: Float in [-0.55,0.47] {
            let p = P(x,-0.42,0)
            let canvas = x<0 ? rgb(0x68887d) : rgb(0x78918a)
            box(p+up*0.135,P(0.92,2.39,0.15),graphite,7)
            for side: Float in [-1,1] {
                for end: Float in [-1,1] {
                    let wheel = p+P(side*0.38,end*0.92,IndoorTyres.floorZ+0.13)
                    tube(wheel-across*0.09,wheel+across*0.09,0.13,rubber,12,material:7)
                }
            }
            // Loose hem below the tie-down, pulled tight over the seat.
            let rings = [
                Ring(p+up*0.12,0.488,1.27,0.34), Ring(p+up*0.17,0.491,1.27,0.34),
                Ring(p+up*0.30,0.473,1.24,0.34), Ring(p+up*0.33,0.468,1.235,0.34),
                Ring(p+up*0.51,0.486,1.23,0.42), Ring(p+P(0,0.06,0.67),0.45,1.08,0.55),
                Ring(p+P(0,0.28,0.91),0.35,0.73,0.65), Ring(p+P(0,0.36,0.966),0.29,0.41,0.52),
                Ring(p+P(0,0.39,0.97),0.01,0.01)]
            shell(rings,across,along,canvas,0.21,48,garment:.cloth,relief:{ row,d in
                let angle = atan2(d.y,d.x)
                let ripple = cos(14*angle+Float(row)*0.5)+sin(9*angle+3*x)
                return ripple*(row<2 ? 0.019 : row>6 ? 0.002 : 0.011)
            },pattern:{ row,j in
                if row==2 || j==7 || j==17 || j==31 || j==41 { return graphite }
                return row==0 ? canvas*0.76 : canvas
            })
        }
        let next = IndoorTyres.column(track)
        place(next.point,next.forward)
        box(P(0,0,3.87),P(0.27,0.3,7.74),beam)
        for (index,guardTyre) in IndoorTyres.guards(track).enumerated() {
            place(guardTyre.point,next.forward)
            for i in 0..<(index == 0 ? 3 : 2) {
                let z = IndoorTyres.floorZ+0.12+Float(i)*0.24
                barrierTyre(P(0,0,z),axle:up,radius:guardTyre.radius,halfWidth:0.12)
            }
        }
        place()
    }

    func turnMarkers(_ track: Circuit,tint: P = lime, keepingClearOf pit: CircuitPitLane? = nil) {
        for c in track.corners {
            let p = track.section(c.apex)
            let outside = -left(p.forward)*c.sign
            let pos = p.point+outside*(track.barrierOffset(at:c.apex,side:-c.sign)+0.48)
            // Leave the actual return and merge openings unobstructed.
            if let pit, pit.branches.contains(where:{ branch in
                branch.contains(where:{ distance(pos,$0.point) < pit.halfWidth+0.95 })
            }) { continue }
            let face = normalize(outside+p.forward*0.35)
            place(pos,face)
            if track.deckRoute != nil { origin.z = track.height(at:pos,station:c.apex) }
            box(P(0,0,0.64),P(0.085,0.1,1.28),steel)
            box(P(0,0,1.12),P(1.58,0.12,0.78),ink)
            // Recessed smoked face, a folded lip and two retaining clips.
            box(P(0,-0.065,1.12),P(1.52,0.012,0.69),rgb(0x111821),23)
            box(P(0,-0.07,1.49),P(1.58,0.09,0.055),tint)
            for side: Float in [-1,1] {
                box(P(side*0.77,-0.07,1.12),P(0.034,0.05,0.71),steel,17)
            }
            // The slanted glyph grid starts half a cell left and above
            // centre. Leave a gutter on both left and right turn boards.
            let halfCell: Float = 0.43/14
            word(String(format:"%02d",c.number),P(0.375*c.sign+halfCell,-0.077,1.11-halfCell),0.43,white,material:15)
            // The arrow next to the number lights first in both directions.
            // Both lamps carry the same board ID in the fractional part of
            // the flat material attribute. No per-frame mesh updates.
            let board = Float(c.number % 64)/64
            emitters.append(VenueEmitter(world(P(0,-0.12,1.12)),(c.sign > 0 ? 26 : 28)+board,forward,0.63))
            for (index,x) in [Float(-0.075),-0.345].enumerated() {
                let lamp: Float = (c.sign > 0 ? 26 : 28) + Float(index) + board
                let a = P(x*c.sign,-0.081,0.86)
                let b = a+P(-0.22*c.sign,0,0.25), d = a+P(0,0,0.5)
                let gap = P(-0.16*c.sign,0,0)
                quad(a,b,b+gap,a+gap,tint,lamp)
                quad(b,d,d+gap,b+gap,tint,lamp)
            }
        }
        place()
    }
}
