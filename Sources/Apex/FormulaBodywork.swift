import RacingCore
import simd

extension Mesh {
    // Rings run rear to front. The last rings fold back inside the inlet so
    // its dark throat has depth when seen from the garage or another car.
    func formulaSidepod(_ side: Float, paint: P) {
        let stations: [(Float,Float,Float,Float,Float)] = [
            (-1.39,0.27,0.29,0.08,0.08),(-1.11,0.34,0.33,0.15,0.12),
            (-0.81,0.42,0.37,0.20,0.16),(-0.48,0.48,0.42,0.29,0.19),
            (-0.15,0.50,0.49,0.34,0.20),(0.18,0.53,0.52,0.31,0.16),
            (0.38,0.53,0.53,0.29,0.12),(0.46,0.53,0.54,0.27,0.10),
            (0.47,0.53,0.54,0.235,0.066),(0.33,0.53,0.54,0.19,0.043)]
        let rings = stations.map { Ring(P(side*$0.1,$0.0,$0.2),$0.3,$0.4,0.62) }
        shell(rings,across*side,up,carbon,0.62,24,pattern: { j,i in
            if j == 8 { return ink }
            if j == 7 { return white }
            if i >= 14 && i < 22 { return carbon }
            if (i+j/2)%24 == 0 { return white }
            return paint
        })
        let rim = [(-1.38,0.46),(-1.11,0.68),(-0.51,0.86),(0.23,0.87),(0.60,0.71)]
        let floor = rim.map { y,x in Ring(P(Float(x)*side*0.5,Float(y),0.13),Float(x)*0.5,0.045,0.32) }
        shell(floor,across,up,carbon,0.22,12)
        // High shoulder round the driver's seat, open down the centre.
        let edge = [Ring(P(side*0.255,-0.56,0.64),0.10,0.18),
                    Ring(P(side*0.275,-0.28,0.62),0.09,0.17),
                    Ring(P(side*0.30,0.10,0.55),0.065,0.13),
                    Ring(P(side*0.25,0.47,0.49),0.08,0.15)]
        shell(edge,across,up,paint,0.58)
    }

    func formulaAero(_ paint: P, number: Int) {
        // A shallow central section rises and sweeps back at each front
        // endplate. Each blade has a distinct leading and trailing edge.
        func foil(_ sections: [(Float,Float,Float,Float)], thickness: Float, pitch: Float, tint: P) {
            let chord = P(0,cos(pitch),-sin(pitch))
            let normal = P(0,sin(pitch),cos(pitch))
            let rings = sections.map { Ring(P($0.0,$0.1,$0.2),$0.3,thickness,0.86) }
            shell(rings,chord,normal,tint,0.52,16)
        }
        for blade in 0..<3 {
            let i = Float(blade)
            let spans: [Float] = [-0.93,-0.76,-0.51,-0.27,0,0.27,0.51,0.76,0.93]
            foil(spans.map { x in
                let t = abs(x)
                return (x,2.19-0.16*i-0.20*t*t,0.12+0.059*i+0.10*t*t,0.112+0.035*t)
            },thickness:0.016,pitch:0.10+i*0.15,tint:blade == 2 ? paint : carbon)
        }
        for side: Float in [-1,1] {
            shell([Ring(P(side*0.88,2.12,0.14),0.025,0.048),
                   Ring(P(side*0.93,1.96,0.19),0.023,0.105),
                   Ring(P(side*0.94,1.71,0.23),0.020,0.147)],across,up,paint,0.56,14)
            // Swan-neck supports leave the working surface of the rear wing clear.
            pipe([P(side*0.14,-1.53,0.39),P(side*0.16,-1.71,0.84),
                  P(side*0.16,-1.89,0.91)],0.031,graphite)
            shell([Ring(P(side*0.74,-1.78,0.82),0.026,0.12),
                   Ring(P(side*0.75,-1.91,0.78),0.03,0.23),
                   Ring(P(side*0.75,-2.13,0.84),0.027,0.245),
                   Ring(P(side*0.74,-2.20,0.94),0.02,0.13)],across,up,paint,0.5,16)
        }
        let rearSpan: [Float] = [-0.74,-0.66,-0.48,0,0.48,0.66,0.74]
        foil(rearSpan.map { x in (x,-1.90+0.08*x*x,0.77+0.27*x*x,0.15) },
             thickness:0.034,pitch:0.17,tint:carbon)
        foil(rearSpan.map { x in (x,-2.10+0.06*x*x,0.94+0.13*x*x,0.13) },
             thickness:0.030,pitch:0.52,tint:paint)
        // Raised airbox behind the helmet, narrowing down onto the gearbox.
        let cover = [
            Ring(P(0,-1.79,0.39),0.12,0.19),Ring(P(0,-1.43,0.48),0.20,0.30),
            Ring(P(0,-1.05,0.62),0.25,0.42),Ring(P(0,-0.79,0.71),0.24,0.48),
            Ring(P(0,-0.58,0.76),0.22,0.52),Ring(P(0,-0.45,0.81),0.18,0.43)]
        shell(cover,across,up,paint,0.64,28,pattern: { j,i in
            if i > 14 { return graphite }
            if i == 3 || i == 10 { return white }
            return j == 0 ? carbon : paint
        })
        shell([Ring(P(0,-0.76,1.12),0.125,0.13),Ring(P(0,-0.52,1.17),0.158,0.123,0.68),
               Ring(P(0,-0.402,1.165),0.155,0.116,0.66),Ring(P(0,-0.397,1.165),0.114,0.079,0.70),
               Ring(P(0,-0.46,1.165),0.095,0.061,0.76)],across,up,ink,0.48,24,pattern: { j,_ in
            j == 3 ? ink : j == 2 ? white : paint
        })
        let fin = [Ring(P(0,-1.64,0.63),0.012,0.055),Ring(P(0,-1.22,0.80),0.023,0.20),
                   Ring(P(0,-0.86,0.96),0.024,0.23),Ring(P(0,-0.66,1.06),0.023,0.175)]
        shell(fin,across,up,graphite,0.4,12)
        tube(P(0,-1.59,0.45),P(0,-1.87,0.47),0.082,alloy,18,end:0.067)
        tube(P(0,-1.87,0.47),P(0,-1.876,0.471),0.055,ink,18)
        for x: Float in [-0.55,-0.28,0,0.28,0.55] {
            let fence = [Ring(P(x,-1.40,0.13),0.009,0.034),Ring(P(x,-1.76,0.19),0.011,0.104),
                         Ring(P(x,-1.99,0.25),0.01,0.17)]
            shell(fence,across,up,graphite,0.2,8)
        }
        box(P(0,-1.99,0.30),P(0.12,0.065,0.12),red)
        let saved = rotation, offset = translation
        translation += saved*P(0,1.14,0.595)
        rotation = saved*simd_float3x3(simd_quatf(angle:-1.71,axis:across))
        word(String(number),.zero,0.16,white)
        rotation = saved; translation = offset
    }
}
