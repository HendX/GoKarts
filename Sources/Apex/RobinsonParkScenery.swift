import RacingCore
import simd

extension Mesh {
    func robinsonPark(_ frame: KartSiteFrame) {
        southernBoundary(frame)
        parkBoundary(frame)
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
        parkTrees(frame)
        for (i,p) in [V(336,456),V(412,458),V(518,471),V(741,307)].enumerated() {
            serviceBay(at:frame.point(p),forward:normalize(frame.point(p)-frame.point(V(p.x,1000))),
                       shade:i==1 ? rgb(0x375370) : white,rack:i==2)
        }
        marshalHut(frame.point(V(155,1110)),lookingAt:frame.point(V(395,1060)),board:"P1")
        marshalHut(frame.point(V(2291,595)),lookingAt:frame.point(V(2165,896)),board:"P2")
        for p in [V(132,1340),V(646,258)] {
            place(frame.point(p))
            box(up*1.25,P(4.4,5.8,2.5),rgb(0x9f9b87),9)
            box(up*2.61,P(4.8,6.3,0.22),rgb(0x657c70),8)
        }
        place()
    }
}
