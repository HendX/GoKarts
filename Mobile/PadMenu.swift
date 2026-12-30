import Combine
import GameController
import SwiftUI

/// Latch until release, including the button used to enter a new screen.
struct PadMenu: ViewModifier {
    enum Key: Hashable { case scoring, qualifying, secondGrid, finalPoints, raceLength, preset, resumeEvent, previous, next, mode, accept, back, shorter, longer, difficulty, studio, colourLeft, colourRight }
    var editingLook = false
    let action: (Key) -> Void
    @Environment(\.scenePhase) private var phase
    @State private var held: Set<Key>?
    private let timer = Timer.publish(every:1/30,on:.main,in:.common).autoconnect()
    func body(content: Content) -> some View {
        content.onReceive(timer) { _ in
            guard phase == .active, let pad = GCController.current?.extendedGamepad ?? GCController.controllers().first?.extendedGamepad else {
                held = nil
                return
            }
            var keys = Set<Key>()
            if !editingLook {
                let x = pad.rightThumbstick.xAxis.value, y = pad.rightThumbstick.yAxis.value
                if abs(x) > 0.72 && abs(y) < 0.4 { keys.insert(x > 0 ? .raceLength : .secondGrid) }
                if abs(y) > 0.72 && abs(x) < 0.4 { keys.insert(y > 0 ? .qualifying : .finalPoints) }
            }
            if !editingLook && pad.buttonOptions?.isPressed == true { keys.insert(.scoring) }
            if !editingLook && pad.leftTrigger.isPressed { keys.insert(.previous) }
            if !editingLook && pad.rightTrigger.isPressed { keys.insert(.next) }
            if pad.dpad.up.isPressed { keys.insert(.previous) }
            if pad.dpad.down.isPressed { keys.insert(.next) }
            if pad.dpad.left.isPressed { keys.insert(editingLook ? .colourLeft : .mode) }
            if pad.dpad.right.isPressed { keys.insert(editingLook ? .colourRight : .mode) }
            if !editingLook && pad.rightThumbstickButton?.isPressed == true { keys.insert(.preset) }
            if !editingLook && pad.leftThumbstickButton?.isPressed == true { keys.insert(.resumeEvent) }
            if pad.buttonY.isPressed { keys.insert(.studio) }
            if pad.buttonA.isPressed || pad.buttonMenu.isPressed { keys.insert(.accept) }
            if pad.buttonB.isPressed { keys.insert(.back) }
            if pad.buttonX.isPressed { keys.insert(.difficulty) }
            if pad.leftShoulder.isPressed { keys.insert(.shorter) }
            if pad.rightShoulder.isPressed { keys.insert(.longer) }
            guard held != keys else { return }
            let edge = keys.subtracting(held ?? keys)
            held = keys
            if edge.count == 1, let key = edge.first { action(key) }
        }
    }
}
