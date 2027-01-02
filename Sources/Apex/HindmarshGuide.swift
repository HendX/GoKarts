import Foundation
#if !BAKED_SCENE
import RacingCore
#endif

enum Hindmarsh {
    // Venue technique with visual landmarks from the onboards.
    static let guideURL = URL(string:"https://p1entertainment.com.au/go-karting/")!
    static let onboardURL = URL(string:"https://www.youtube.com/watch?v=iJTRRbRw_NI&t=507s")!
    static func hasBlock(_ point: V,side: Float) -> Bool {
        BarrierResponse.hindmarshBlock(point,side:side)
    }
    static func columnStation(_ track: Circuit) -> Float { track.corners[11].apex }
    static func cue(_ turn: Corner) -> String {
        switch turn.number {
        case 1: return "Approach the fast left from the right and ease off the accelerator."
        case 2: return "Wait to turn left so you can pick up the throttle early for T03."
        case 3: return "Carry the acceleration from the first left through the second."
        case 4: return "Shed speed before steering into the tight right. Use the available width."
        case 5: return "Clip the inside of the quick right, then let the kart run out."
        case 6: return "Use the first apex to aim straight through the chicane."
        case 7: return "Aim late and follow the left-hand tyre island into T08."
        case 8: return "As the roller-door straight opens, unwind the wheel and use the exit width."
        case 9,10: return "Treat both lefts as one long bend. Build power from roughly halfway around."
        case 11,12: return "Carry speed into the sweeping right and line up the second half."
        case 13: return "Start wide and aim for the inside to carry speed onto the main straight."
        default: return ""
        }
    }
    static let chargerX = HindmarshPitLane.islandX + 0.62
    static let annexLeft = HindmarshPitLane.entryX - 6
    static let perimeter: [V] = [V(27,-3.9),V(-17,-3.9),V(-17,-29),V(annexLeft,-29),
                                 V(annexLeft,-3.9),V(-46,-3.9),V(-46,48),V(27,48)]
}
