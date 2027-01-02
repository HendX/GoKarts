import RacingCore
import simd

extension Mesh {
    func robinsonPark(_ frame: KartSiteFrame,_ park: TrackDocument.SprintPark,chains: [[V]]) {
        southernBoundary(frame)
        parkBoundary(frame)
        for (row,chain) in chains.enumerated() {
            for (a,b) in zip(chain,chain.dropFirst()) {
                let start = a, delta = b-start
                let count = max(1,Int((length(delta)/0.62).rounded()))
                for i in 0..<count {
                    let p = start+delta*((Float(i)+0.5)/Float(count))
                    let tint = row == 6 || row == 8 ? rubber : rgb(0xc5c2b6)
                    barrierTyre(ground(p,0.15),axle:up,radius:0.33,halfWidth:0.15,paint:tint)
                }
            }
        }
        for p in park.poles {
            place(frame.point(p))
            tube(.zero,up*park.poleHeight,0.15,steel,8,end:0.068)
            // Preserve the surveyed model's mounting datum when adjusting the poles.
            let mount = 10.1 + (park.poleHeight - 10.2)
            box(P(0,0,mount),P(1.45,0.4,0.36),graphite)
        }
        parkTrees(frame,trees:park.trees)
        for (i,p) in park.bays.enumerated() {
            serviceBay(at:frame.point(p),forward:normalize(frame.point(p)-frame.point(V(p.x,1000))),
                       shade:i==1 ? rgb(0x375370) : white,rack:i==2)
        }
        for (i,post) in park.posts.enumerated() {
            marshalHut(frame.point(V(post.x,post.y)),lookingAt:frame.point(V(post.z,post.w)),board:"P"+String(i+1))
        }
        for p in park.sheds {
            place(frame.point(p))
            box(up*1.25,P(4.4,5.8,2.5),rgb(0x9f9b87),9)
            box(up*2.61,P(4.8,6.3,0.22),rgb(0x657c70),8)
        }
        place()
    }
}
