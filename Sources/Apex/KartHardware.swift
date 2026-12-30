import RacingCore
import simd

extension Mesh {
    /// Fixed attachment points live in the cached shell. Distances are in
    /// chassis metres, with +X on the driver's right and +Y forward.
    func kartHardware(_ vehicle: Vehicle) {
        for side: Float in [-1,1] {
            let mount = P(side*0.31,KartRear.longitudinal,KartRear.radius)
            tube(mount-across*0.036,mount+across*0.036,0.044,graphite,16,material:17)
            for s: Float in [-1,1] {
                let lip = mount+across*s*0.036
                tube(lip,lip+across*s*0.006,0.034,alloy,18,material:12)
            }
            let base = P(side*0.31,0.44,0.13)
            tube(base,base+P(-side*0.24,0.045,0.002),0.016,red,12,material:18)
            for y: Float in [-0.53,-0.25,0.22,0.44] {
                let center = P(0.31*side,y,0.13)
                for j in 0..<3 {
                    let a = center+along*Float(j-1)*0.003
                    tube(a,a+along*0.003,0.034+(j==1 ? 0.001:0),rgb(0xba3025),12,material:18)
                }
            }
        }
        let column = P(0,0.43,0.195)
        for s: Float in [-1,1] {
            tube(P(0.19*s,0.48,0.13),column,0.009,steel,10,material:12)
        }
        guard vehicle != .electric else { return }
        let sprocket = P(0.258,KartRear.longitudinal,KartRear.radius)
        let clutch = P(sprocket.x,-0.322,0.244)
        // Tangents common to the sprocket and clutch. Outer plates span the
        // roller centre line on both sides of the chain.
        let direction = normalize(clutch-sprocket), top = cross(across,direction)
        let sine: Float = (0.095-0.026)/distance(clutch,sprocket)
        for side: Float in [-1,1] {
            let normal = direction*sine+top*sqrt(1-sine*sine)*side
            let a = sprocket+normal*0.095, b = clutch+normal*0.026
            tube(a,b,0.006,graphite,6,material:17)
            for i in 0..<18 {
                let pin = a+(b-a)*((Float(i)+0.5)/18)
                tube(pin-across*0.007,pin+across*0.007,0.0034,steel,5,material:12)
            }
        }
        for (center,r) in [(sprocket,Float(0.094)),(clutch,0.026)] {
            tube(center-across*0.004,center+across*0.004,r,rgb(0xb19c68),36,material:17)
            tube(center-across*0.014,center+across*0.014,min(0.039,r*0.7),alloy,16,material:12)
        }
        for i in 0..<36 {
            let a = Float(i)*Float.pi/18
            let n = along*cos(a)+up*sin(a)
            tube(sprocket+n*0.093,sprocket+n*0.099,0.004,graphite,5,material:17)
            if i%6==0 {
                let p = sprocket+n*0.049
                tube(p-across*0.008,p+across*0.008,0.006,steel,6,material:12)
            }
        }
        // A separate satin sleeve and dark bore keep the pipe open at the tip.
        if vehicle == .two {
            let outlet = P(-0.403,-0.606,0.332)
            tube(outlet,outlet-across*0.018,0.021,rgb(0x8a7867),24,material:17)
            tube(outlet-across*0.018,outlet-across*0.019,0.016,ink,24)
            for x: Float in [-0.097,0.013] {
                let p = P(x,-0.606,0.332)
                tube(p,p+across*0.009,0.079,steel,32,material:17)
                tube(p-up*0.076,p+P(0,0.05,-0.19),0.008,graphite,8,material:12)
            }
        }
    }

    func ventilatedBrake() {
        let rotor = P(-0.37,KartRear.longitudinal,KartRear.radius)
        // Friction faces, inner and outer walls, ventilated bridge and carrier.
        func dir(_ k: Int) -> P {
            let a = Float(k)*Float.pi/24
            return along*cos(a)+up*sin(a)
        }
        for i in 0..<48 {
            let u = dir(i), v = dir(i+1)
            for offset: Float in [-0.006,0.003] {
                let a = rotor+across*offset, b = a+across*0.003
                for x in [a,b] {
                    quad(x+u*0.065,x+v*0.065,x+v*0.105,x+u*0.105,alloy,17)
                }
                for r: Float in [0.065,0.105] {
                    quad(a+u*r,a+v*r,b+v*r,b+u*r,steel,17)
                }
            }
            if i%2==0 {
                let p = rotor+u*0.085
                tube(p-across*0.004,p+across*0.004,0.009,graphite,5,material:17)
            }
            if i%8==0 {
                tube(rotor+u*0.02,rotor+u*0.07,0.011,graphite,8,material:17)
                let p = rotor+u*0.069
                tube(p-across*0.011,p+across*0.011,0.005,rgb(0xba965d),6,material:17)
            }
        }
        let caliper = rotor+P(0,-0.045,0.08)
        mould(caliper,P(0.058,0.081,0.061),rgb(0xb42d23))
        for side: Float in [-1,1] {
            for y: Float in [-0.018,0.018] {
                let boss = caliper+along*y+across*(0.025*side)
                tube(boss,boss+across*0.008*side,0.014,red,14,material:18)
                tube(boss+across*0.008*side,boss+across*0.011*side,0.006,alloy,6,material:12)
            }
        }
        pipe([caliper,caliper+up*0.053,P(-0.32,-0.31,0.157),P(-0.33,0.42,0.166),P(-0.374,0.67,0.158)],0.0045,graphite)
    }
}
