/// Grid coordinates are relative to the direction selected for the race.
/// Station and lateral offset locate the vehicle centre inside the painted U.
public struct GridBox {
    public let station, lane, length, width: Float
    public let section: Section
}

extension Circuit {
    public func gridBox(_ position: Int) -> GridBox {
        precondition(position >= 0)
        let singleSeater = grandPrix != nil
        let length: Float = singleSeater ? 4.9 : 2.18
        let width: Float = singleSeater ? 2.4 : 1.64
        let right = !position.isMultiple(of:2)
        let row = singleSeater ? position : position/2
        let frontGap: Float = venue == .hindmarsh ? 0.63 : 0.9
        let stagger: Float = right && !singleSeater && venue != .hindmarsh ? 0.65 : 0
        let station = -frontGap-length/2-Float(row)*(singleSeater ? 6.5 : 4.25)-stagger
        let halfRoad = self.width(at:station)/2
        let lane = min(venue == .hindmarsh ? 1.27 : halfRoad*0.48,halfRoad-width/2-0.08)*(right ? -1 : 1)
        let road = section(station)
        return GridBox(station:station,lane:lane,length:length,width:width,
                       section:Section(point:road.across(lane),forward:road.forward))
    }
}
