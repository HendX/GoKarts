import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Coordinates in the approved 1238 × 2006 Brickyard Road plan, north up.
/// The historical scale is unknown. The timing beam is on the shed straight.
public enum PortElliot {
    public static let lightPoles = [V(654,312),V(778,696),V(850,1238),V(844,1690),V(484,1070)]
    public static let poleGuardRadius: Float = 0.47

    static let turns: [MappedTurn] = {
        let bends: [(name: String, knots: [V])] = [
            ("Shed bend", [V(540,1065),V(537,1042),V(539,1029),V(549,1003),V(565,991),V(581,977),V(607,967)]),
            ("West hook", [V(665,955),V(691,947),V(704,935),V(709,915),V(697,862)]),
            ("North approach", [V(662,783),V(625,700),V(565,471)]),
            ("Northern loop", [V(545,273),V(553,235),V(562,207),V(577,186),V(598,170),V(631,151),V(660,147),
                               V(678,150),V(704,156),V(734,171),V(755,190),V(768,205),V(779,226),V(787,267),V(786,293)]),
            ("Infield return", [V(755,385),V(694,469),V(685,488),V(682,521),V(688,551),V(696,565),V(705,571)]),
            ("Middle S", [V(761,585),V(790,601),V(811,620),V(837,652),V(842,664),V(845,682),V(844,713),V(838,730),V(826,751),V(812,765)]),
            ("S exit", [V(797,790),V(788,815),V(788,866),V(793,899),V(804,952)]),
            ("East sweep", [V(830,1010),V(850,1050),V(856,1068)]),
            ("East kink", [V(864,1151),V(873,1179),V(879,1188),V(937,1251)]),
            ("Eastern loop", [V(977,1288),V(986,1300),V(992,1316),V(994,1331),V(989,1351),V(968,1388)]),
            ("Dogleg", [V(944,1429),V(934,1461),V(932,1481),V(937,1501),V(950,1520),V(959,1531)]),
            ("South approach", [V(1001,1558),V(1012,1570),V(1038,1625),V(1042,1640),V(1042,1653),V(1027,1699)]),
            ("Southern loop", [V(993,1756),V(959,1811),V(939,1838),V(917,1856),V(892,1862),V(875,1862),V(854,1856),V(810,1826)]),
            ("Home bend", [V(703,1707),V(686,1686),V(663,1626),V(654,1590)])
        ]
        let knots = bends.flatMap(\.knots)
        var index = 0
        return bends.map { bend in
            var points = [V]()
            for corner in bend.knots {
                // Identical quadratic fillets to the review drawing. Elevate
                // each to a cubic so the shared circuit builder can sample it.
                func trim(toward p: V) -> V {
                    corner + (p-corner)*min(0.5,36/distance(corner,p))
                }
                let entry = trim(toward:knots[(index+knots.count-1)%knots.count])
                let exit = trim(toward:knots[(index+1)%knots.count])
                if let last = points.last {
                    if distance(last,entry) > 0.001 {
                        let third = (entry-last)/3
                        points += [last+third,entry-third,entry]
                    }
                } else { points.append(entry) }
                points += [(entry+2*corner)/3,(exit+2*corner)/3,exit]
                index += 1
            }
            return MappedTurn(bend.name,points)
        }
    }()

    /// Two rows along the curved kerbs of the shed apron, with a clear
    /// central aisle. Both driving directions share the physical fleet.
    public static func stagedKarts(in pit: CircuitPitLane, site: KartSiteFrame) -> [Section] {
        let bays = [V(539,1302), V(533,1275), V(527,1248)]
        return bays.flatMap { bay -> [Section] in
            let point = site.point(bay)
            let row = pit.path.min { distance_squared($0.point,point) < distance_squared($1.point,point) }!
            return [-1,1].map { side in
                Section(point:row.across(1.74*side),forward:row.forward)
            }
        }
    }

    // The photo establishes a curved, kerbed staging lane on the shed side.
    // Its two merges are reconstructed on the same straight as the map trace.
    static let pitHalfWidth: Float = 2.45
    static let pitRoad = MappedTurn("Shed pit lane", [
        V(631,1484), V(624,1452), V(591,1412), V(568,1382),
        V(548,1356), V(541,1312), V(533,1275),
        V(524,1232), V(514,1183), V(506,1151),
        V(499,1124), V(501,1105), V(512,1084),
        V(524,1062), V(537,1056), V(538,1038)
    ]).sampled(maxStep:6)
}

extension Circuit {
    /// Keep the grassy infield open. The perimeter fence and the outside
    /// of infield turns have a physical face in the same place in reverse.
    public func hasBarrier(index: Int, side: Float) -> Bool {
        if let installation {
            let faces = isReversed || anticlockwise ? installation.data.reverseFaces : installation.frame.faces
            return faces.isEmpty || faces[self.index(index)] & (side > 0 ? 1 : 2) != 0
        }
        if worldCircuit == .nuriootpa { return false } // Individually mapped tyre walls.
        guard worldCircuit == .portElliot else { return true }
        if side == (isReversed ? -1 : 1) { return true }
        let s = station(self.index(index)), c = corner(at:s)
        return side == -c.sign && (c.start...c.end).contains(s)
    }
}
