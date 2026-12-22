import RacingCore
import simd

extension Mesh {
    func robinsonPark(_ frame: KartSiteFrame) {
        for (row,chain) in RobinsonPark.tyreWalls.enumerated() {
            for (a,b) in zip(chain,chain.dropFirst()) {
                let start = frame.point(a), delta = frame.point(b)-start
                let count = max(1,Int((length(delta)/0.62).rounded()))
                for i in 0..<count {
                    let p = start+delta*((Float(i)+0.5)/Float(count))
                    let tint = row == 6 || row == 8 ? rubber : rgb(0xc5c2b6)
                    barrierTyre(ground(p,0.15),axle:up,radius:0.33,halfWidth:0.15,paint:tint)
                }
            }
        }
        for p in RobinsonPark.poles {
            place(frame.point(p))
            tube(.zero,up*10.2,0.15,steel,8,end:0.068)
            box(P(0,0,10.1),P(1.45,0.4,0.36),graphite)
        }
        for (i,p) in RobinsonPark.trees.enumerated() {
            place(frame.point(p))
            let h = Float(8+i%5)
            tube(.zero,up*h*0.79,0.28,rgb(0x776e60),7,end:0.12)
            for branch in 0..<3 {
                let a = Float(i+branch)*2.4
                let top = P(cos(a)*1.55,sin(a)*1.55,h*(0.74+0.08*Float(branch)))
                tube(up*h*0.33,top,0.15,rgb(0x8a8174),6,end:0.06)
                leafyBough(top,P(3.1,3.4,2.6),rgb(0x57694d),seed:i*3+branch)
            }
        }
        for p in [V(132,1340),V(646,258)] {
            place(frame.point(p))
            box(up*1.25,P(4.4,5.8,2.5),rgb(0x9f9b87),9)
            box(up*2.61,P(4.8,6.3,0.22),rgb(0x657c70),8)
        }
        place()
    }
}
