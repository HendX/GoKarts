import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Traced in the supplied 2738 × 2112 aerial. Coordinates are image pixels,
/// scaled by the mapped circuit builder to the club's published 502 metres.
public enum RobinsonPark {
    static let beam = V(1128,1505)
    static let turns = [
        MappedTurn("Turn 1",[V(2120,1484),V(2265,1480),V(2333,1456),V(2372,1371),
                              V(2406,1297),V(2460,1181),V(2494,1110)]),
        MappedTurn("Turn 2",[V(2494,1110),V(2545,1004),V(2470,930),V(2363,914),
                              V(2245,896),V(2158,908),V(2077,817)]),
        MappedTurn("Turn 3",[V(1833,506),V(1722,365),V(1688,352),V(1558,389),
                              V(1451,420),V(1331,423),V(1235,457)]),
        MappedTurn("Turn 4",[V(1235,457),V(1111,501),V(1009,627),V(997,706),
                              V(984,783),V(1044,854),V(1159,859),
                              V(1246,862),V(1364,847),V(1457,842)]),
        MappedTurn("Turn 5",[V(1457,842),V(1607,826),V(1716,892),V(1780,980),
                              V(1860,1092),V(1835,1174),V(1683,1179)]),
        MappedTurn("Turn 6",[V(1180,1182),V(966,1185),V(832,1105),V(752,990),
                              V(702,918),V(655,893),V(584,904)]),
        MappedTurn("The sweeper",[V(584,904),V(454,920),V(374,1009),V(396,1198),
                                   V(418,1402),V(457,1527),V(678,1518)])
    ]

    // The grey spur through the western break and the marked out-grid
    // are distinct in the supplied image. The in-grid stop and transfer
    // are game assumptions. Do not pave a loop behind the building.
    static let pitRoad = MappedTurn("Return",[
        V(584,904),V(512,913),V(454,947),V(392,965),
        V(343,979),V(312,971),V(269,979),
        V(226,987),V(190,1009),V(135,1016)
    ]).sampled(maxStep:8)

    static let departure = MappedTurn("Out-grid",[
        V(133,1447),V(160,1480),V(188,1519),V(226,1556),
        V(273,1602),V(324,1616),V(380,1597),
        V(460,1570),V(503,1521),V(678,1518)
    ]).sampled(maxStep:8)

    public static let poles = [V(884,1299),V(1947,1338),V(2189,1248),V(1560,957),V(1668,539)]
    public static let trees = [V(1174,674),V(1746,726),V(2136,1114),V(2240,1077),V(1353,1673),
                               V(247,327),V(489,387),V(736,409),V(1033,270),V(1453,235),
                               V(1743,193),V(1993,276),V(2273,453),V(2481,588),V(2596,830),
                               V(2591,1430),V(2355,1596),V(1910,1700),V(1613,1753),V(812,1684),V(548,1696)]
    /// Same chains drive the tyre meshes and the collision index.
    public static let tyreWalls: [[V]] = {
        var walls = [
            [V(399,1554),V(350,1560),V(310,1532),V(269,1425),V(245,1287),V(240,1121),V(259,1022)],
            [V(315,880),V(394,791),V(512,765),V(718,753),V(755,758)],
            [V(771,748),V(776,721),V(886,553),V(1020,407),V(1174,351),V(1429,286),V(1605,249),V(1753,258),V(1880,318),V(1965,404)],
            [V(1940,462),V(2088,539),V(2156,654),V(2207,724),V(2330,733),V(2501,708)],
            [V(2682,1044),V(2665,1138),V(2585,1290),V(2465,1487),V(2400,1532)],
            [V(418,1680),V(620,1676),V(959,1671),V(1354,1650),V(1800,1630),V(2110,1599)],
            [V(790,757),V(873,865),V(974,961),V(1080,1002),V(1202,1014),V(1394,1011),V(1528,987)],
            [V(929,1307),V(1150,1338),V(1570,1349),V(1870,1346),V(1912,1328)],
            [V(1314,594),V(1416,641),V(1534,670)]
        ]
        for p in poles { walls.append((0...16).map { p+unit(Float($0) * .pi/8)*25 }) }
        return walls
    }()
}
