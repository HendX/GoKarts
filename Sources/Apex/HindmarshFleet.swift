import RacingCore
import simd

// P1 adult fleet. The onboard clip iJTRRbRw_NI (5:00–5:31) shows the
// front arches, dark wrap, raised tail and centre brake lamp. Fit these
// to the shared wall envelope. The supplied top and three-quarter fleet
// photos guide the panel breaks, vent rows and harness. Sections are estimates.
enum FleetTyre {
    static let frontRadius: Float = 0.120
    static let frontHalfWidth: Float = 0.052
    static let rearHalfWidth: Float = 0.084
}
extension Mesh {
    typealias PlatePrinter = (Mesh,P,Float,P) -> Void

    private func plateNumber(_ number:Int,_ center:P,_ height:Float,_ ink:P) {
        if let platePrinter { platePrinter(self,center,height,ink) }
        else { word(String(number),center,height,ink) }
    }

    func hindmarshBody(_ trim: P,braking: Bool,number: Int,wrap: KartVinyl = .classic) {
        let bodyColour = trim, ivory = wrap.accent
        let polymer = rgb(0x17181e)
        mould(P(0,-0.01,0.091),P(0.735,1.47,0.046),rubber)

        // Sweep the replaceable crash rail around both wheel pairs. The
        // outer band stands proud of the painted upper return. Each side
        // meets at the centre of the nose and tail.
        let radius = ElectricFootprint.cornerRadius
        let x = ElectricFootprint.halfWidth-radius
        let y = ElectricFootprint.halfLength-radius
        let belt: Float = 0.007
        var front = [V(0,y+radius-belt),V(0.31,y+radius-belt)]
        for i in 0...8 {
            let angle = Float(i)*Float.pi/16
            front.append(V(x,y)+V(sin(angle),cos(angle))*(radius-belt))
        }
        let rail = front+[V(x+radius-belt,0.29),V(x+radius-belt,-0.29)]
            + front.reversed().map { V($0.x,-$0.y) }
        for side: Float in [-1,1] {
            let path = rail.map { P(side*$0.x,$0.y,0.14) }
            // The upper lip rises over the nose while the lower impact
            // edge and horizontal contact envelope remain continuous.
            shell(path.map { Ring($0,0.086,0.005,0.32) },up,along,polymer,0.19,16,followPath:true,
                  skin:{ index,d in
                // Lift only the top edge. Tilting the section axes opens
                // a seam where the two mirrored bumper halves meet.
                let p = path[index]
                let rise: Float = p.y > 0.95 ? 0.068*max(0,1-abs(p.x)/0.48) : 0
                return up*(rise*max(0,d.x))
            },
                  pattern:{ _,i in
                if i == 0 || i == 15 { return graphite }
                return i == 4 || i == 11 ? graphite : polymer
            })
            shell(path.map { Ring($0,0.032,belt,0.54) },up,along,carbon,0.16,12,followPath:true)
            // Paired recessed fixings and a break between replaceable rail sections.
            for y: Float in [-0.74,-0.32,-0.26,0.26,0.32,0.74] {
                for z: Float in [0.094,0.186] {
                    tube(P(side*0.699,y,z),P(side*0.705,y,z),0.009,steel,6,material:12)
                }
            }
            for y: Float in [-0.29,0.29] {
                box(P(side*0.703,y,0.14),P(0.004,0.008,0.152),ink)
            }
            for x: Float in [0.135,0.368] {
                for z: Float in [0.093,0.186] {
                    tube(P(side*x,1.011,z),P(side*x,1.017,z),0.009,alloy,6,material:12)
                }
            }
            // Energy absorbers between the replaceable wrap and the frame.
            for end: Float in [-1,1] {
                let support = [Ring(P(0,0.91*end,0.146),0.10,0.07,0.46),
                               Ring(P(0.385*side,0.91*end,0.146),0.10,0.07,0.46),
                               Ring(P(0.516*side,0.90*end,0.146),0.096,0.071,0.46),
                               Ring(P(0.61*side,0.874*end,0.146),0.064,0.068,0.55)]
                shell(support,along,up,polymer,0.21,12)
            }
            // Replaceable side battery lid and a separate black belt below.
            let pod = [Ring(P(side*0.509,-0.36,0.193),0.147,0.096,0.43),
                       Ring(P(side*0.541,-0.29,0.211),0.149,0.125,0.39),
                       Ring(P(side*0.566,0.10,0.201),0.126,0.122,0.43),
                       Ring(P(side*0.579,0.27,0.194),0.106,0.1,0.5),
                       Ring(P(side*0.593,0.336,0.166),0.088,0.062,0.7)]
            let podStart = vertices.count
            shell(pod,across*side,up,bodyColour,wrap.finish?.shine ?? 0.42,24,pattern:{ j,i in
                if i < 1 || i > 7 { return polymer }
                return (2...4).contains(i) ? ivory : bodyColour
            })
            printVinyl(from:podStart,wrap:wrap,paint:trim,excluding:[polymer,bodyColour*0.82])
            for y: Float in [-0.246,0.241] {
                tube(P(side*0.676,y,0.18),P(side*0.705,y,0.18),0.012,alloy,8,material:12)
            }
            frontArch(side,bodyColour,wrap)
            rearArch(side,bodyColour,wrap)
        }

        // Low toe enclosure and fixed column shroud, independent of the
        // wheel and steering knuckles. Keep the boot openings either side.
        let bow = [Ring(P(0,0.77,0.218),0.404,0.019,0.54),
                   Ring(P(0,0.812,0.238),0.545,0.052,0.5),
                   Ring(P(0,0.872,0.224),0.585,0.055,0.55),
                   Ring(P(0,0.971,0.208),0.558,0.039,0.55),
                   Ring(P(0,1.009,0.188),0.51,0.032,0.6)]
        let bowStart = vertices.count
        shell(bow,across,up,polymer,wrap.finish?.shine ?? 0.42,32,skin:{ _,d in
            // Carry the nose back around the tyres, leaving the pedal bays open.
            P(0,-0.125*d.x*d.x,0)
        },pattern:{ j,i in
            if j == 0 || i > 15 { return polymer }
            let band = min(i,15-i)
            return (2...4).contains(band) ? ivory : bodyColour
        })
        printVinyl(from:bowStart,wrap:wrap,paint:trim,excluding:[polymer,polymer*0.82])
        let fairing = [Ring(P(0,0.407,0.503),0.095,0.03,0.62),
                       Ring(P(0,0.44,0.5),0.125,0.056,0.6),
                       Ring(P(0,0.52,0.44),0.114,0.069,0.68),
                       Ring(P(0,0.71,0.286),0.066,0.046,0.61),
                       Ring(P(0,0.818,0.247),0.072,0.041,0.6)]
        let fairingStart = vertices.count
        shell(fairing,across,up,polymer,wrap.finish?.shine ?? 0.42,24,pattern:{ j,i in
            if i == 3 || i == 8 { return ivory }
            return (2...9).contains(i) ? bodyColour : polymer
        })
        printVinyl(from:fairingStart,wrap:wrap,paint:trim,excluding:[polymer,polymer*0.82])
        noseBoard(number,wrap:wrap)

        fleetBackrest(trim,number:number,wrap:wrap)

        // The rear service cover bridges both arches. Recess the central
        // brake lamp in a separate dark plinth above the impact belt.
        let tail = [Ring(P(0,-1.009,0.195),0.428,0.03,0.52),
                    Ring(P(0,-0.930,0.215),0.515,0.046,0.46),
                    Ring(P(0,-0.819,0.231),0.45,0.051,0.52),
                    Ring(P(0,-0.762,0.284),0.516,0.062,0.52),
                    Ring(P(0,-0.675,0.333),0.49,0.06,0.66),
                    Ring(P(0,-0.604,0.357),0.417,0.049,0.66)]
        let tailStart = vertices.count
        shell(tail,across,up,polymer,wrap.finish?.shine ?? 0.42,32,pattern:{ j,i in
            if j >= 3 { return polymer }
            return ((6...9).contains(i) ? bodyColour : ivory)
        })
        printVinyl(from:tailStart,wrap:wrap,paint:trim,excluding:[polymer,polymer*0.82])
        mould(P(0,-0.782,0.335),P(0.357,0.059,0.064),carbon,0.5)
        let lens = vertices.count
        mould(P(0,-0.813,0.336),P(0.294,0.016,0.031),braking ? rgb(0xff3c1e) : rgb(0x661619),0.55,0.72)
        if braking {
            for i in lens..<vertices.count { vertices[i].color.w = 24 }
        }
    }

    // The P1 side view shows a separate, upright pad supported from below.
    // Keep the oval outline continuous around the printed number. The hoop
    // and freestanding rectangular plate belong to a different seat style.
    func fleetBackrest(_ trim: P,number: Int,wrap: KartVinyl) {
        let cushion = [
            Ring(P(0,-0.453,0.907),0.087,0.123,0.86),
            Ring(P(0,-0.460,0.907),0.112,0.150,0.86),
            Ring(P(0,-0.474,0.907),0.124,0.163,0.86),
            Ring(P(0,-0.498,0.907),0.129,0.167,0.86),
            Ring(P(0,-0.508,0.907),0.129,0.167,0.86),
            Ring(P(0,-0.525,0.907),0.123,0.161,0.86),
            Ring(P(0,-0.534,0.907),0.111,0.146,0.86)]
        shell(cushion,across,up,rubber,0.19,32,pattern:{ j,_ in j == 3 ? graphite : rubber })
        let badge = [Ring(P(0,-0.533,0.907),0.106,0.139,0.86),
                     Ring(P(0,-0.536,0.907),0.103,0.136,0.86)]
        let backing = wrap.board?.base ?? rgb(0xf3d151)
        shell(badge,across,up,backing,0.32,32)
        plateNumber(number,P(0,-0.537,0.9),0.102,wrap.board?.digits ?? ink)

        // The shoulder wings sweep forward around the torso. Loft the
        // rolled lip into the last section rather than adding a flat slab.
        let back = [Ring(P(0,-0.322,0.37),0.207,0.043,0.5),
                    Ring(P(0,-0.358,0.455),0.224,0.041,0.53),
                    Ring(P(0,-0.393,0.549),0.225,0.034,0.55),
                    Ring(P(0,-0.415,0.619),0.209,0.031,0.58),
                    Ring(P(0,-0.422,0.649),0.190,0.033,0.61),
                    Ring(P(0,-0.424,0.666),0.166,0.028,0.63),
                    Ring(P(0,-0.423,0.673),0.141,0.016,0.68)]
        let cup: [Float] = [0.132,0.108,0.086,0.054,0.036,0.021,0.011]
        shell(back,across,along,carbon,0.28,32,skin:{ j,d in
            along*(cup[j]*abs(d.x)) - up*(0.014*d.x*d.x)
        },pattern:{ j,i in j == 4 ? graphite : (i < 16 ? rubber : carbon) })

        for side: Float in [-1,1] {
            let upright = [P(side*0.156,-0.427,0.54),P(side*0.156,-0.45,0.634),
                            P(side*0.146,-0.483,0.69),P(side*0.130,-0.5,0.738),
                            P(side*0.128,-0.502,0.795),P(side*0.128,-0.502,0.92)]
            shell(upright.map { Ring($0,0.009,0.009) },across,along,steel,0.56,10,followPath:true)
            tube(P(side*0.104,-0.502,0.91),P(side*0.139,-0.502,0.91),0.014,alloy,10)
            let anchor = P(side*0.155,-0.406,0.598)
            tube(anchor,anchor-along*0.048,0.018,graphite,10)
            // Parallel webbing runs over the bucket rim to the rear deck.
            let belt = [P(side*0.106,-0.607,0.414),P(side*0.113,-0.461,0.633),
                        P(side*0.113,-0.437,0.664),P(side*0.113,-0.414,0.674),
                        P(side*0.113,-0.388,0.659),P(side*0.113,-0.353,0.612)]
            shell(belt.map { Ring($0,0.022,0.003,0.32) },across,along,trim,0.12,8,garment:.cloth,followPath:true)
            box(P(side*0.106,-0.616,0.414),P(0.063,0.046,0.03),graphite)
            tube(P(side*0.106,-0.633,0.414),P(side*0.106,-0.644,0.414),0.009,alloy,8,material:12)
        }
    }

    private func noseBoard(_ number: Int,wrap: KartVinyl) {
        // Apply the plate in fairing space so digits stay attached when
        // the complete shell is placed on a moving or banked kart.
        let axes = rotation, base = translation
        defer { rotation = axes; translation = base }
        let normal = normalize(P(0,0.68,1))
        translation += axes*P(0,0.515,0.514)
        rotation = axes*simd_float3x3(columns:(-across,-normal,cross(across,normal)))
        let board = wrap.board ?? .yellow
        mould(.zero,P(0.17,0.018,0.125),wrap.accent,0.5)
        mould(P(0,-0.01,0),P(0.155,0.006,0.111),board.base,0.48)
        plateNumber(number,P(0,-0.014,-0.006),0.074,board.digits)
    }

    private func frontArch(_ side: Float,_ paint: P,_ wrap: KartVinyl) {
        // Rolled edge above the entire steering envelope. The louvres
        // follow the crown, with a narrow reveal at both ends of each slot.
        let arch: [(Float,Float,Float)] = [(0.226,0.273,0.146),(0.327,0.312,0.149),
            (0.402,0.353,0.155),(0.47,0.367,0.156),(0.55,0.368,0.155),
            (0.637,0.346,0.151),(0.704,0.305,0.141),(0.742,0.275,0.123)]
        // Tuck each short fender inside the rail above the steered tyre.
        let ribs = arch.map { y,z,width in
            let inset = max(0,y-0.55)*0.20
            return Ring(P(side*(0.531-inset),y,z-0.022),width-0.01,0.022,0.48)
        }
        let ribsStart = vertices.count
        shell(ribs,across*side,up,carbon,wrap.finish?.shine ?? 0.42,24,pattern:{ j,i in
            if i > 7 || i < 3 { return carbon }
            return paint
        })
        printVinyl(from:ribsStart,wrap:wrap,paint:paint,excluding:[carbon,carbon*0.82])
        for i in 1...4 {
            let axis = ribs[i+1].center-ribs[i].center
            let run = normalize(axis)*0.008, out = across*0.062
            for fraction: Float in [0.24,0.76] {
                let edge = ribs[i].center+axis*fraction+up*0.023
                quad(edge-out-run,edge+out-run,edge+out+run,edge-out+run,ink)
                tube(edge-out-run,edge+out-run,0.002,graphite,6)
            }
        }
        for y: Float in [0.32,0.712] {
            tube(P(side*0.686,y,0.206),P(side*0.621,y,y<0.4 ? 0.285 : 0.252),0.012,graphite,8)
        }
    }

    private func rearArch(_ side: Float,_ paint: P,_ wrap: KartVinyl) {
        let arch = [Ring(P(0.502*side,-0.945,0.214),0.111,0.034,0.55),
                    Ring(P(0.522*side,-0.763,0.312),0.145,0.042,0.55),
                    Ring(P(0.538*side,-0.672,0.364),0.15,0.032,0.46),
                    Ring(P(0.535*side,-0.516,0.382),0.157,0.026,0.4),
                    Ring(P(0.53*side,-0.382,0.35),0.162,0.032,0.46),
                    Ring(P(0.514*side,-0.287,0.29),0.158,0.04,0.44)]
        let archStart = vertices.count
        shell(arch,across*side,up,paint,wrap.finish?.shine ?? 0.42,24,pattern:{ j,i in
            if i > 10 || i < 2 || j == 4 { return carbon }
            if j == 0 { return i < 5 ? carbon : paint }
            if j == 3 { return carbon }
            return (4...8).contains(i) ? paint : carbon
        })
        printVinyl(from:archStart,wrap:wrap,paint:paint,excluding:[carbon,paint*0.82])
        // Split flashes taper down the two sloping sections of the
        // standard rear cover. Custom designs own the entire print area.
        if !wrap.custom {
            func crown(_ index: Int,_ dx: Float) -> P {
                let ring = arch[index]
                return ring.center + P(side*dx,0,ring.v+0.001)
            }
            let tip = crown(1,0.012)
            quad(crown(3,-0.054),crown(3,-0.006),crown(2,0.018),crown(2,-0.024),wrap.accent)
            tri(crown(2,-0.024),crown(2,0.018),tip,wrap.accent)
            tri(crown(3,0.005),crown(3,0.048),crown(2,0.033),wrap.accent)
        }
        // Service access on the left and a guarded cut-off on the right.
        let deck = P(0.53*side,-0.502,0.411)
        if side < 0 {
            mould(deck,P(0.174,0.158,0.022),graphite)
            box(deck+up*0.012,P(0.137,0.114,0.005),wrap.accent)
            for offset: Float in [-0.044,0.044] {
                let latch = deck+along*offset+up*0.016
                tube(latch-across*0.087,latch+across*0.087,0.005,carbon,8)
            }
        } else {
            mould(deck,P(0.098,0.091,0.025),carbon)
            tube(deck+up*0.013,deck+up*0.023,0.029,steel,12)
            tube(deck+up*0.023,deck+up*0.036,0.021,rgb(0xbc2126),12)
        }
    }
}
