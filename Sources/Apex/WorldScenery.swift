import Foundation
import simd
import RacingCore

/// Materials for the four reconstructed outdoor sites. Geometry is authored
/// in metres in the forward site frame and reused when driving in reverse.
struct VenueScenery {
    let garage: TrackDocument.Garage?
    let turf: Int
    let groundColor, shoulder, kerbA, kerbB, barrierA, barrierB: P
    init?(_ track: Circuit) {
        if let grounds = track.scenery?.grounds {
            if let colours = grounds.edging {
                garage = nil
                turf = grounds.turf
                (groundColor,shoulder,kerbA,kerbB,barrierA,barrierB) =
                    (rgb(turf),rgb(colours[0]),rgb(colours[1]),rgb(colours[2]),rgb(colours[3]),rgb(colours[4]))
                return
            }
            guard let g = grounds.garage else { return nil }
            garage = g
            turf = grounds.turf
            (groundColor,shoulder,kerbA,kerbB,barrierA,barrierB) =
                (rgb(turf),rgb(g.shoulder),rgb(g.kerbA),rgb(g.kerbB),rgb(g.barrierA),rgb(g.barrierB))
            return
        }
        let site = track.worldCircuit
        guard let site else { return nil }
        let colors: [Int]
        switch site {
        case .bolivar,.bolivarClassic: colors = [0xa59868,0xaca081,0xa04336,0xdedbc9,0x33383a,0xd2cdbb]
        case .mallala: colors = [0x998960,0x978773,0xb73b32,0xe4e2d9,0x3d4244,0xc94932]
        case .xkarts,.xkartsJunior: colors = [0x978d65,0x837b6c,0xc74632,0xe4dbcf,0x303334,0xce4b31]
        case .pooraka: colors = [TrackDocument.RentalYard.reference.turf,0x74706a,0xd24533,0xd4d6cd,0x393d3c,0xcbb9a2]
        case .kartmania: colors = [0x918975,0x75736d,0xe8b348,0x292a2e,0xdfad2d,0x30333a]
        case .bahrain: colors = [0xc4a57b,0xbdaa91,0xdf4035,0xf1ece2,0x373638,0xc5c2b8]
        case .nuriootpa: colors = [TrackDocument.SprintPark.reference.turf,0xc4b59a,0x387bb6,0xe3e4d7,0x3974a8,0xd9dacf]
        case .wackersdorf: colors = [0x75814c,0x678340,0xb84339,0xdadbd1,0x30322e,0x42443d]
        case .leMans: colors = [0x7a8f50,0x6d9547,0x275c9d,0xe8c54b,0x375e84,0xd3c16d]
        case .granja: colors = [0x698348,0x749645,0xcf4037,0xe3dfd4,0xa74235,0xdedcd3]
        default: return nil
        }
        garage = .reference(site,palette:colors)
        turf = colors[0]
        (groundColor,shoulder,kerbA,kerbB,barrierA,barrierB) =
            (rgb(colors[0]),rgb(colors[1]),rgb(colors[2]),rgb(colors[3]),rgb(colors[4]),rgb(colors[5]))
    }
}

extension Mesh {
    func internationalSite(_ track: Circuit, _ venue: VenueScenery) {
        guard let layout = venue.garage else { return }
        let span = track.mapSpan, center = track.mapCenter
        let straight = track.section(0)
        // Pick the paddock side from the circuit footprint, independently of
        // the first kink's handedness. Put the pit complex outside the ribbon.
        let side: Float = dot(center-straight.point,left(straight.forward)) >= 0 ? -1 : 1
        let pits = straight.across(side*(track.wallOffset+12))
        let along = straight.forward
        place(pits,along)
        let bays = layout.bays, pitch = layout.pitch
        let length = Float(bays)*pitch
        let wall = rgb(layout.wall), trim = rgb(layout.trim)
        box(P(-side*3.92,0,1.62),P(0.16,length,3.24),wall*0.76,9)
        for end: Float in [-1,1] {
            box(P(0,end*length/2,1.62),P(8,0.19,3.24),wall,9)
        }
        box(P(side*2.2,0,0.012),P(12.4,length+1.4,0.06),rgb(0x989892))
        for bay in 0..<bays {
            let y = (Float(bay)+0.5)*pitch-length/2
            let column = P(side*3.91,y-pitch/2,1.60)
            box(column,P(0.22,0.16,3.2),trim,13)
            box(P(column.x,column.y,0.055),P(0.40,0.34,0.11),trim,13)
            for offset: Float in [-0.13,0.13] {
                let pin = P(column.x+offset,column.y+0.09,0.11)
                tube(pin,pin+up*0.044,0.029,steel,6,material:12)
            }
            box(P(0,y-pitch/2,1.25),P(7.8,0.12,2.5),wall*0.74)
            box(P(side*3.69,y,2.98),P(0.44,pitch-0.17,0.35),steel,12)
            let bottom: Float = bay%4 == 0 ? 0.09 : bay%3 == 0 ? 1.52 : 2.51
            let top: Float = 2.86
            box(P(side*3.84,y,(bottom+top)/2),P(0.095,pitch-0.20,top-bottom),rgb(0x83918e),12)
            for h in stride(from:bottom+0.04,to:top,by:0.15) {
                box(P(side*3.89,y,h),P(0.055,pitch-0.21,0.020),rgb(0x697773))
            }
            if bottom>1 && bay%3 == 1 {
                serviceTrolley(P(side*4.75,y+0.55,0.05),tint:trim)
            }
            if bottom>1 {
                box(P(-side*1.54,y,0.85),P(0.76,pitch*0.67,0.11),steel)
                box(P(-side*1.51,y+0.28,0.41),P(0.58,0.72,0.76),trim)
                box(P(-side*0.27,y,2.78),P(0.25,pitch*0.60,0.10),white)
            }
            if bay%2 == 0 {
                tube(P(side*3.90,y-pitch/2,2.2),P(side*5.34,y-pitch/2,3.16),0.048,trim,6)
            }
        }
        box(P(side*0.56,0,3.36),P(9.9,length+1.1,0.28),white)
        box(P(side*5.51,0,3.35),P(0.15,length+1.2,0.32),trim)
        switch layout.roof {
        case .tower:
            for sign: Float in [-1,1] {
                box(P(sign*4.45,0,4.20),P(0.08,length,0.1),steel)
                for i in 0...20 {
                    box(P(sign*4.45,length*(Float(i)/20-0.5),3.89),P(0.07,0.07,0.88),steel)
                }
            }
            box(P(0,0,5.5),P(7.4,9.8,4),wall)
            box(P(0,0,8),P(8.8,12.2,1.9),rgb(0x4e707f))
            box(P(0,0,9.1),P(10.1,14,0.34),white)
        case .terrace:
            // Raised viewing deck and shaded spectator seating at the paddock.
            box(P(-side,0,4.55),P(6.7,length*0.68,2.2),rgb(0x526668))
            for i in -5...5 {
                box(P(side*4.7,Float(i)*4,5.1),P(0.17,0.17,3.2),rgb(0x883e36))
            }
            box(P(side,0,6.8),P(11.5,length*0.86,0.26),rgb(0xc5c8c2))
        case .office:
            box(P(0,0,4.4),P(6,13,2.2),rgb(0x535e62))
            box(P(0,0,5.7),P(8.7,15,0.36),rgb(0x893e34))
        case .flat: break
        }
        if let turn = layout.moundTurn {
            let hairpin = track.corners[turn-1], q = track.section(hairpin.apex)
            place(q.across(-hairpin.sign*(track.wallOffset+26)),q.forward)
            oval(P(0,0,-0.6),P(13,30,3.8),rgb(0x739047),24,rings:9)
        }
        if layout.lights > 0 {
            // Floodlight arrays along the paddock and outfield perimeter.
            let poles = layout.lights
            for i in 0..<poles {
                let station = track.length*Float(i)/Float(poles)
                let q = track.section(station)
                let outer: Float = dot(q.point-center,left(q.forward)) >= 0 ? 1 : -1
                let point = q.across(outer*(track.wallOffset+7))
                if track.road.contains(where:{ distance_squared($0.point,point)<pow(track.wallOffset+1,2) }) { continue }
                place(point,q.forward)
                tube(.zero,up*15.8,0.24,steel,8,end:0.105,material:12)
                for h in [Float(15.1),16] {
                    box(P(0,0,h),P(3.7,0.43,0.79),graphite)
                    for lamp in -2...2 { box(P(Float(lamp)*0.70,-0.23,h),P(0.59,0.07,0.58),rgb(0xf3ecd7)) }
                }
            }
        }
        // Keep the backdrop outside the footprint, with gaps for the paddock.
        for i in 0..<layout.trees {
            let a = Float(i)*2.39996
            let r = Float(1.48)+Float(i%7)*0.065
            let pos = center+V(cos(a),sin(a))*(span*0.5+V(repeating:15))*r
            place(pos)
            let h = Float(7+(i*7)%11)
            if layout.surround == .dunes {
                oval(P(0,0,-1.5),P(34+h,17+h*0.65,3+h*0.25),[rgb(0xb39a7d),rgb(0xc9b294)][i%2],15,rings:5)
            } else if layout.surround == .pine {
                conifer(height:h,seed:i)
            } else {
                let leaves = layout.surround == .grove ? [rgb(0x355735),rgb(0x597343),rgb(0x47603b)] : [rgb(0x526347),rgb(0x657650),rgb(0x829367)]
                tube(.zero,up*(0.71*h),0.33,rgb(0x6e604b),7,end:0.14)
                leafyBough(up*(0.72*h),P(h*0.45,h*0.39,h*0.35),leaves[i%3],seed:i)

            }
        }
        place()
    }
}
