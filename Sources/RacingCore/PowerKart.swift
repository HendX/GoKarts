import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Operator illustration, 1280 × 1100. Keep the fitted controls in image
/// coordinates for overlay review. No survey or geographic heading implied.
enum PowerKart {
    static func rectify(_ p: V) -> V {
        V(p.x - 0.31*p.y, 1.21*(p.y + 0.065*p.x))
    }
    static let beam = rectify(V(1011,637))
    static let turns: [MappedTurn] = {
        let controls: [[V]] = [
            [V(978,531),V(966,494),V(944,482),V(901,478)],
            [V(805,469),V(737,463),V(733,482),V(706,524)],
            [V(706,524),V(685,557),V(613,554),V(570,526),V(539,506),V(520,498),V(481,494)],
            [V(397,480),V(338,470),V(338,413),V(394,410),V(459,407),V(487,416),V(539,425)],
            [V(539,425),V(604,436),V(690,441),V(672,372),V(659,322),V(636,305),V(563,310)],
            [V(263,332),V(205,336),V(194,353),V(207,396)],
            [V(231,475),V(246,523),V(269,535),V(333,542)],
            [V(333,542),V(385,548),V(410,551),V(429,595)],
            [V(429,595),V(440,627),V(467,646),V(525,642)],
            [V(823,624),V(866,621),V(890,645),V(902,684)],
            [V(912,717),V(935,793),V(863,781),V(794,769)],
            [V(558,728),V(524,722),V(423,720),V(365,719),V(322,718),V(304,738),V(316,776)],
            [V(349,880),V(361,918),V(383,944),V(440,940),V(480,937),V(500,927),V(518,907)],
            [V(518,907),V(535,888),V(549,884),V(598,880)],
            [V(975,850),V(1054,844),V(1068,823),V(1051,766)]
        ]
        return controls.enumerated().map { MappedTurn("Turn "+String($0.offset+1),$0.element.map(rectify)) }
    }()
}
