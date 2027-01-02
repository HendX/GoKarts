import Foundation
/// Metric surroundings registered against the north end of the photographed shed.
public enum PortElliotSurvey {
    public struct Building: Codable, Equatable, Sendable {
        public let id: Int
        public let outline: [V]
        public let roof: [Int]
    }

    public struct Road: Codable, Equatable, Sendable {
        public enum Kind: String, Codable, Sendable { case main, street, service, aisle, unsealed }
        public let id: Int
        public let kind: Kind
        public let points: [V]
    }

    // Midpoint of the two northern corners in the approved, north-up plan.
    static let shedAnchor = V(444,1088)
}

extension KartSiteFrame {
    public func portElliotPoint(_ eastNorth: V) -> V {
        point(PortElliotSurvey.shedAnchor) - left(mapUp)*eastNorth.x + mapUp*eastNorth.y
    }

    func portElliotOffset(_ world: V) -> V {
        let d = world-point(PortElliotSurvey.shedAnchor)
        return V(d.x*mapUp.y-d.y*mapUp.x,d.x*mapUp.x+d.y*mapUp.y)
    }
}
