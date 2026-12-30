import RacingCore
import simd

// P1 adult fleet. The onboard clip iJTRRbRw_NI (5:00–5:31) shows the
// front arches, dark wrap, raised tail and centre brake lamp. Fit these
// to the shared wall envelope. Wheel sections and panel forms are estimates.
enum FleetTyre {
    static let frontRadius: Float = 0.120
    static let frontHalfWidth: Float = 0.052
    static let rearHalfWidth: Float = 0.084
}
extension Mesh {
    func hindmarshBody(_ trim: P,braking: Bool,number: Int,wrap: KartWrap = .classic) {
        let bodyColour = trim, ivory = wrap.accent
        let polymer = rgb(0x24242a)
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
            shell(path.map { Ring($0,0.086,0.005,0.32) },up,along,polymer,0.19,16,followPath:true,
                  pattern:{ j,i in
                if i == 0 || i == 15 { return (j == 1 || j == 21) ? ivory : bodyColour }
                return i == 4 || i == 11 ? graphite : polymer
            })
            shell(path.map { Ring($0,0.032,belt,0.54) },up,along,carbon,0.16,12,followPath:true)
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
                       Ring(P(side*0.526,-0.29,0.211),0.168,0.125,0.39),
                       Ring(P(side*0.521,0.10,0.201),0.17,0.122,0.43),
                       Ring(P(side*0.523,0.27,0.194),0.159,0.1,0.5),
                       Ring(P(side*0.54,0.336,0.166),0.143,0.062,0.7)]
            shell(pod,across*side,up,bodyColour,0.46,24,pattern:{ j,i in
                if i > 10 || i < 2 { return polymer }
                return wrap.panel(trim,i == 3 ? ivory : bodyColour,band:i,row:j)
            })
            for y: Float in [-0.246,0.241] {
                tube(P(side*0.676,y,0.18),P(side*0.705,y,0.18),0.012,alloy,8,material:12)
            }
            frontArch(side,bodyColour,ivory)
            rearArch(side,bodyColour,ivory)
        }

        // Low toe enclosure and fixed column shroud, independent of the
        // wheel and steering knuckles. Keep the boot openings either side.
        let bow = [Ring(P(0,0.746,0.218),0.358,0.019,0.54),
                   Ring(P(0,0.797,0.238),0.465,0.052,0.5),
                   Ring(P(0,0.865,0.224),0.398,0.055,0.55),
                   Ring(P(0,0.972,0.208),0.451,0.039,0.55),
                   Ring(P(0,1.009,0.188),0.405,0.032,0.6)]
        shell(bow,across,up,polymer,0.3,24,pattern:{ j,i in
            j == 0 ? polymer : wrap.panel(trim,i == 3 || i == 8 ? ivory : bodyColour,band:i,row:j)
        })
        let fairing = [Ring(P(0,0.407,0.503),0.095,0.03,0.62),
                       Ring(P(0,0.44,0.5),0.125,0.056,0.6),
                       Ring(P(0,0.52,0.44),0.119,0.069,0.68),
                       Ring(P(0,0.71,0.286),0.126,0.046,0.61),
                       Ring(P(0,0.802,0.238),0.17,0.041,0.6)]
        shell(fairing,across,up,polymer,0.36,24,pattern:{ j,i in
            j >= 2 && (2...9).contains(i) ? bodyColour : polymer
        })
        // One high number panel per kart. Keep the driver trim colour on
        // the plate surround and harness to distinguish online opponents.
        let hoop = [P(-0.222,-0.438,0.318),P(-0.179,-0.498,0.995),P(-0.164,-0.503,1.052),
                    P(-0.123,-0.509,1.089),P(-0.068,-0.51,1.104),P(0.068,-0.51,1.104),
                    P(0.123,-0.509,1.089),P(0.164,-0.503,1.052),P(0.179,-0.498,0.995),
                    P(0.222,-0.438,0.318)]
        shell(hoop.map { Ring($0,0.014,0.014) },along,up,alloy,0.62,12,followPath:true)
        // The webbing is tensioned against a cross tube behind the
        // bucket. Terminate both ends at visible mechanical fixings.
        tube(P(-0.202,-0.471,0.654),P(0.202,-0.471,0.654),0.013,steel,12,material:12)
        mould(P(0,-0.604,0.414),P(0.142,0.068,0.048),carbon,0.42)
        for side: Float in [-1,1] {
            let strap = [P(0.028*side,-0.624,0.423),P(0.166*side,-0.487,0.655),
                         P(0.166*side,-0.477,0.67),P(0.166*side,-0.46,0.667),P(0.152*side,-0.444,0.63)]
            shell(strap.map { Ring($0,0.025,0.004,0.32) },across,along,trim,0.12,8,garment:.cloth,followPath:true)
            tube(P(0.037*side,-0.635,0.421),P(0.037*side,-0.643,0.421),0.013,alloy,6,material:12)
        }
        mould(P(0,-0.523,0.898),P(0.348,0.028,0.3),trim,0.34)
        mould(P(0,-0.54,0.898),P(0.323,0.012,0.275),rgb(0xf3d151),0.33)
        word(String(number),P(0,-0.548,0.885),0.174,ink)

        // The rear service cover bridges both arches. Recess the central
        // brake lamp in a separate dark plinth above the impact belt.
        let tail = [Ring(P(0,-1.009,0.195),0.428,0.03,0.52),
                    Ring(P(0,-0.930,0.215),0.515,0.046,0.46),
                    Ring(P(0,-0.819,0.231),0.45,0.051,0.52),
                    Ring(P(0,-0.762,0.284),0.516,0.062,0.52),
                    Ring(P(0,-0.675,0.333),0.49,0.06,0.66),
                    Ring(P(0,-0.604,0.357),0.417,0.049,0.66)]
        shell(tail,across,up,polymer,0.42,32,pattern:{ j,i in
            if j >= 3 { return polymer }
            return wrap.panel(trim,(6...9).contains(i) ? bodyColour : ivory,band:i,row:j)
        })
        mould(P(0,-0.782,0.335),P(0.357,0.059,0.064),carbon,0.5)
        let lens = vertices.count
        mould(P(0,-0.813,0.336),P(0.294,0.016,0.031),braking ? rgb(0xff3c1e) : rgb(0x661619),0.55,0.72)
        if braking {
            for i in lens..<vertices.count { vertices[i].color.w = 24 }
        }
    }

    private func frontArch(_ side: Float,_ paint: P,_ stripe: P) {
        // Rolled edge above the entire steering envelope. The louvres
        // follow the crown, with a narrow reveal at both ends of each slot.
        let arch: [(Float,Float,Float)] = [(0.293,0.261,0.113),(0.337,0.316,0.142),
            (0.402,0.353,0.155),(0.47,0.367,0.156),(0.55,0.368,0.155),
            (0.637,0.346,0.151),(0.706,0.30,0.143),(0.783,0.229,0.103)]
        let ribs = arch.map { Ring(P(side*0.531,$0.0,$0.1-0.014),$0.2+0.009,0.014,0.61) }
        shell(ribs,across*side,up,carbon,0.52,24,pattern:{ j,i in
            if j == 0 || j == 6 || i > 10 || i < 1 { return carbon }
            return i == 2 ? stripe : paint
        })
        for i in 1...5 {
            let a = arch[i], b = arch[i+1]
            let axis = P(0,b.0-a.0,b.1-a.1)
            let mid = P(side*0.531,a.0,a.1)+axis*0.46
            let run = normalize(axis)*0.006
            let out = across*0.066
            let edge = mid+up*0.001
            quad(edge-out-run,edge+out-run,edge+out+run,edge-out+run,carbon)
            tube(edge-out-run,edge+out-run,0.002,graphite,6)
        }
        for y: Float in [0.32,0.751] {
            tube(P(side*0.686,y,0.206),P(side*0.621,y,y<0.4 ? 0.285 : 0.252),0.012,graphite,8)
        }
    }

    private func rearArch(_ side: Float,_ paint: P,_ stripe: P) {
        let arch = [Ring(P(0.502*side,-0.945,0.214),0.111,0.034,0.55),
                    Ring(P(0.522*side,-0.763,0.312),0.145,0.042,0.55),
                    Ring(P(0.538*side,-0.672,0.364),0.15,0.032,0.46),
                    Ring(P(0.535*side,-0.516,0.382),0.157,0.026,0.4),
                    Ring(P(0.53*side,-0.382,0.35),0.162,0.032,0.46),
                    Ring(P(0.514*side,-0.287,0.29),0.158,0.04,0.44)]
        shell(arch,across*side,up,paint,0.46,24,pattern:{ j,i in
            if i > 10 || i < 2 { return carbon }
            if j == 0 || i == 5 || i == 6 { return stripe }
            return paint
        })
    }
}
