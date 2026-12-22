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
        let wall = rgb(0xbab9ad), beam = rgb(0x743e38)
        let roof = rgb(0x888b87), glass = rgb(0xd9e4e6)
        func partition(_ a: V,_ b: V) {
            let n = normalize(b-a), span = distance(a,b)
            place((a+b)/2,left(n))
            box(P(0,0,3.6),P(span,0.22,7.2),wall)
            quad(P(-span/2,-0.112,0.01),P(span/2,-0.112,0.01),
                 P(span/2,-0.112,7.16),P(-span/2,-0.112,7.16),wall,9)
            // Wall-mounted conduit, saddles and portal-frame connection plates.
            for h: Float in [4.82,4.91] {
                tube(P(-span/2,-0.19,h),P(span/2,-0.19,h),0.023,rgb(0x858982),8,material:12)
            }
            // Recessed precast panel joints and braced steel bays.
            for i in 1...3 {
                box(P(0,-0.113,Float(i)*1.75),P(span,0.009,0.018),wall*0.78)
            }
            var bay = 0
            for x in stride(from:-span/2+0.23,to:span/2,by:6.4) {
                box(P(x,-0.16,3.55),P(0.18,0.17,7.1),beam)
                box(P(x,-0.26,3.55),P(0.27,0.05,7.1),beam*1.13,13)
                box(P(x,-0.286,5.78),P(0.38,0.025,0.61),beam*0.95,13)
                for dx: Float in [-0.124,0.124] {
                    for z: Float in [5.59,5.95] {
                        let bolt = P(x+dx,-0.30,z)
                        tube(bolt,bolt-along*0.021,0.035,steel,6)
                    }
                }
                box(P(x,-0.20,0.045),P(0.49,0.36,0.09),rgb(0x666766),13)
                for dx: Float in [-0.18,0.18] {
                    let nut = P(x+dx,-0.32,0.089)
                    tube(nut,nut+up*0.045,0.032,steel,6,material:12)
                }
                if x+6.4<span/2 {
                    box(P(x+3.2,-0.126,3.49),P(0.024,0.026,6.98),wall*0.58)
                    for z: Float in [0.82,2.69,4.44] {
                        for dx: Float in [0.31,6.08] {
                            let tie = P(x+dx,-0.129,z)
                            tube(tie,tie-along*0.006,0.033,wall*0.69,8)
                        }
                    }
                    if bay%4 == 1 { serviceDoor(x+2.95) }
                }
                if x+2.7<span/2 {
                    box(P(x+2.6,-0.20,4.87),P(0.07,0.078,0.17),steel)
                    if bay.isMultiple(of:3) {
                        box(P(x+2.6,-0.19,4.3),P(0.37,0.14,0.4),rgb(0x6d7570))
                        tube(P(x+2.6,-0.20,4.50),P(x+2.6,-0.20,4.83),0.028,steel,8)
                    }
                }
                if bay.isMultiple(of:3), x+6.4<span/2 {
                    tube(P(x,-0.14,0.35),P(x+6.4,-0.14,6.76),0.041,beam,5)
                }
                bay += 1
            }
            place()
        }
        // The wall follows the grid on the driver's right. The pit annex
        // ends before the timing stripe and opens onto the straight.
        let perimeter = Hindmarsh.perimeter
        for i in perimeter.indices { partition(perimeter[i],perimeter[(i+1)%perimeter.count]) }

        func height(_ y: Float) -> Float { 9.4-abs(y-14)*0.066 }
        for x: Float in [-45.98,26.98] {
            for y: Float in [-3.9,14] {
                let end: Float = y < 0 ? 14 : 48
                quad(P(x,y,7.17),P(x,end,7.17),P(x,end,height(end)),P(x,y,height(y)),roof*0.83)
            }
        }
        for i in 0..<19 {
            let x = -47+Float(i)*4
            for y: Float in [-30,14] {
                let end: Float = y < 0 ? 14 : 49
                func panel(_ a: Float,_ b: Float,_ tint: P) {
                    quad(P(a,y,height(y)),P(b,y,height(y)),P(b,end,height(end)),P(a,end,height(end)),tint,8)
                }
                panel(x,x+3.12,roof)
                panel(x+3.12,x+3.88,i.isMultiple(of:2) ? glass : roof*0.92)
                panel(x+3.88,x+4,roof*0.81)
                if i.isMultiple(of:2) {
                    tube(P(x,y,height(y)-0.18),P(x,end,height(end)-0.18),0.085,beam,5)
                    box(P(x,(y+end)/2,6.55),P(0.13,end-y,0.15),beam)
                    for j in 0..<6 {
                        let lo = lerp(y,end,Float(j)/6), hi = lerp(y,end,Float(j+1)/6)
                        let mid = (lo+hi)/2
                        tube(P(x,lo,6.61),P(x,mid,height(mid)-0.21),0.042,beam,5)
                        tube(P(x,mid,height(mid)-0.21),P(x,hi,6.61),0.042,beam,5)
                    }
                }
            }
        }
        func shutter(_ point: V,_ facing: V) {
            place(point,facing)
            box(P(0,0,2.6),P(6.9,0.23,5.2),beam)
            box(P(0,-0.14,2.52),P(6.56,0.08,4.96),rgb(0x858d8e),12)
            for i in 1..<24 {
                box(P(0,-0.19,Float(i)*0.21),P(6.53,0.035,0.019),rgb(0x636b6c))
            }
            for i in -2...2 {
                box(P(Float(i)*1.13,-0.21,3.59),P(0.99,0.055,0.39),ink)
                box(P(Float(i)*1.13,-0.25,3.59),P(0.9,0.026,0.29),rgb(0xc0d2d4))
            }
        }
        shutter(V(26.7,31),V(1,0))
        shutter(V(-45.7,41),V(-1,0))
        place(V(-22,-27.8),V(0,-1))
        for i in -2...2 {
            let x = Float(i)*2.8
            box(P(x,0,2.3),P(2.8,0.24,4.6),rgb(0x535a58))
            box(P(x,-0.14,2.57),P(2.61,0.06,2.0),rgb(0x759298))
            box(P(x,-0.19,2.72),P(2.65,0.03,0.047),ink)
        }

        // Wide displays above the pit observation glazing in the second onboard.
        for x: Float in [-3.6,0,3.6] {
            box(P(x,-0.19,4.04),P(2.91,0.14,1.38),graphite)
            box(P(x,-0.275,4.04),P(2.76,0.035,1.23),rgb(0x162633))
            word(x == 0 ? "P1" : "PIT",P(x,-0.301,4.05),0.46,x == 0 ? red : white)
        }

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

        // Original wall graphic with the converging light trails seen ahead of T1.
        place(V(26.72,3.15),V(1,0))
        box(P(0,0,3.6),P(16.4,0.12,4.8),rgb(0x293237))
        for i in 0..<12 {
            let x = Float(i%6)*0.82+3.38
            let s: Float = i < 6 ? 1 : -1
            let root = P(1.47,-0.071,3.43), tip = P(s*x,-0.071,1.34+Float((i*5)%11)*0.42)
            let tint = i.isMultiple(of:3) ? rgb(0xc1b1a1) : rgb(0xab5047)
            quad(root,root+up*0.019,tip+up*0.13,tip,tint)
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
        place(s.across(turn.sign*(track.wallOffset+1.55)),s.forward)
        for x: Float in [-0.55,0.47] {
            oval(P(x,-0.42,0.56),P(0.56,1.43,0.48),rgb(0x738c81),12,rings:5)
        }
        let next = track.section(Hindmarsh.columnStation(track))
        place(next.across(-(track.wallOffset+0.96)),next.forward)
        box(P(0,0,3.87),P(0.27,0.3,7.74),beam)
        for z: Float in [0.13,0.37,0.61] {
            barrierTyre(P(0,0,z),axle:up,radius:0.49,halfWidth:0.12)
        }
        for y: Float in [-0.76,0.76] {
            barrierTyre(P(0,y,0.22),axle:up,radius:0.39,halfWidth:0.18)
        }
        place()
    }

    func turnMarkers(_ track: Circuit) {
        for c in track.corners {
            let p = track.section(c.apex)
            let outside = -left(p.forward)*c.sign
            let pos = p.point+outside*(track.barrierOffset(at:c.apex,side:-c.sign)+0.48)
            let face = normalize(outside+p.forward*0.35)
            place(pos,face)
            if track.deckRoute != nil { origin.z = track.height(at:pos,station:c.apex) }
            box(P(0,0,0.64),P(0.085,0.1,1.28),steel)
            box(P(0,0,1.12),P(1.58,0.12,0.78),ink)
            let tint = lime
            box(P(0,-0.07,1.49),P(1.58,0.04,0.055),tint)
            word(String(format:"%02d",c.number),P(0.33*c.sign,-0.077,1.09),0.43,white)
            for x: Float in [0.03,-0.25] {
                let a = P(x*c.sign,-0.081,0.86)
                let b = a+P(-0.22*c.sign,0,0.25), d = a+P(0,0,0.5)
                let gap = P(-0.16*c.sign,0,0)
                quad(a,b,b+gap,a+gap,tint)
                quad(b,d,d+gap,b+gap,tint)
            }
        }
        place()
    }
}
