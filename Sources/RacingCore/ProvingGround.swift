import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

extension Circuit {
    /// Closed test loop. The 400 m straights leave room for a 14 m radius
    /// circle on the apron. Uses production road sampling and wall queries.
    package static func provingGround(narrow: Bool) -> Circuit {
        let end = [V(200,0),V(244,0),V(280,36),V(280,80),V(280,124),V(244,160),V(200,160)]
        let other = end.map { V(0,160)-$0 }
        return Circuit(mappedVenue:.outdoor,turns:[MappedTurn("North",end),MappedTurn("South",other)],
                       grid:.zero,metres:800+160*Float.pi,width:narrow ? 8 : 100)
    }
}

extension Drive {
    package init(lab lap: Lap, station: Float, offset: Float, heading: Float, speed: Float, fourContact: Bool = true) {
        let s = lap.track.section(station)
        let p = Pose(point:s.across(offset),forward:s.forward*cos(heading)+left(s.forward)*sin(heading),
                     speed:speed,station:station,input:Controls())
        self.init(lap,start:p,speed:speed)
        if fourContact { useExperimentalContacts() }
        directWheel = true
    }
}
