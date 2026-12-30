import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Local 589 × 1280 reference frame of the supplied Pooraka aerial. North
/// points approximately right. Coordinates are estimates in the picture,
/// not survey points. Only the closed asphalt loop is used for timing.
enum Pooraka {
    static let beam = V(144,588)
    static let turns = [
        // Open sweep out of the workshop straight and the two linked U turns.
        MappedTurn("Turn 1",[V(150,620),V(161,675),V(192,726),V(247,731)]),
        MappedTurn("Turn 2",[V(292,735),V(327,738),V(344,756),V(341,792),
                             V(338,828),V(320,848),V(283,845)]),
        MappedTurn("Turn 3",[V(204,839),V(168,836),V(144,854),V(142,886),
                             V(140,915),V(159,933),V(192,933)]),
        // The long perimeter leg has a shallow bow before the infield.
        MappedTurn("Turn 4",[V(450,939),V(499,940),V(526,918),V(517,867)]),
        MappedTurn("Turn 5",[V(513,844),V(504,793),V(510,750),V(516,694)]),
        MappedTurn("Turn 6",[V(520,657),V(524,623),V(504,608),V(470,613)]),
        MappedTurn("Turn 7",[V(343,631),V(311,636),V(295,616),V(300,584)]),
        MappedTurn("Turn 8",[V(304,560),V(309,530),V(300,519),V(275,502)]),
        // Diagonal cutback, then the hairpin beside the parking apron.
        MappedTurn("Turn 9",[V(215,461),V(204,453),V(198,443),V(199,432),
                             V(200,415),V(214,404),V(233,405)]),
        MappedTurn("Turn 10",[V(454,419),V(475,420),V(489,405),V(489,387),
                              V(489,369),V(475,354),V(456,354)]),
        MappedTurn("Turn 11",[V(152,354),V(116,354),V(100,370),V(98,405)]),
        MappedTurn("Turn 12",[V(98,405),V(95,457),V(117,455),V(126,500)])
    ]

    // Two apron mouths are visible. The building and map pin hide the
    // handling area. Use a stopped transfer, never a shortcut through it.
    static let arrival = MappedTurn("Return",[V(157,354),V(118,354),V(103,344),V(79,344),
                                            V(51,344),V(44,354),V(44,378)]).sampled(maxStep:5)
    static let departure = MappedTurn("Launch",[V(105,657),V(137,673),V(178,725),V(247,731)]).sampled(maxStep:5)
}
