import Combine
import Foundation
import GameController
import SwiftUI

/// Latch until release, including the button used to enter a new screen.
struct PadMenu: ViewModifier {
    enum Key: Hashable { case finish, previousPart, nextPart, scoring, qualifying, secondGrid, finalPoints, raceLength, eventGrid, preset, resumeEvent, previous, next, mode, previousMode, accept, back, shorter, longer, difficulty, studio, colourLeft, colourRight }
    var editingLook = false
    var horizontalNavigation = false
    let action: (Key) -> Void
    @Environment(\.scenePhase) private var phase
    @State private var held: Set<Key>?
    @State private var direction = PadDirection()
    @State private var device: ObjectIdentifier?
    private let timer = Timer.publish(every:1/30,on:.main,in:.common).autoconnect()
    func body(content: Content) -> some View {
        content.onChange(of:phase) { _,_ in held = nil }
        .onReceive(timer) { _ in
            guard phase == .active, let pad = GCController.current?.extendedGamepad ?? GCController.controllers().compactMap(\.extendedGamepad).first else {
                held = nil
                return
            }
            if device != ObjectIdentifier(pad) {
                device = ObjectIdentifier(pad)
                held = nil
            }
            var keys = Set<Key>()
            if !editingLook && !horizontalNavigation {
                if pad.leftThumbstick.xAxis.value > 0.75 { keys.insert(.eventGrid) }
                let x = pad.rightThumbstick.xAxis.value, y = pad.rightThumbstick.yAxis.value
                if abs(x) > 0.72 && abs(y) < 0.4 { keys.insert(x > 0 ? .raceLength : .secondGrid) }
                if abs(y) > 0.72 && abs(x) < 0.4 { keys.insert(y > 0 ? .qualifying : .finalPoints) }
            }
            if !editingLook && pad.buttonOptions?.isPressed == true { keys.insert(.scoring) }
            let dpad = pad.dpad
            let axes = dpad.xAxis.value != 0 || dpad.yAxis.value != 0 ? dpad : pad.leftThumbstick
            var nav = PadState()
            nav.x = editingLook || horizontalNavigation || axes === dpad ? axes.xAxis.value : 0
            nav.y = axes.yAxis.value
            if !editingLook && pad.leftTrigger.isPressed != pad.rightTrigger.isPressed {
                nav.x = 0
                nav.y = pad.leftTrigger.isPressed ? 1 : -1
            }
            if !editingLook && pad.rightThumbstickButton?.isPressed == true { keys.insert(.preset) }
            if !editingLook && pad.leftThumbstickButton?.isPressed == true { keys.insert(.resumeEvent) }
            if pad.buttonY.isPressed { keys.insert(.studio) }
            if pad.buttonA.isPressed { keys.insert(.accept) }
            if pad.buttonMenu.isPressed { keys.insert(editingLook ? .finish : .accept) }
            if editingLook && pad.leftTrigger.isPressed != pad.rightTrigger.isPressed {
                keys.insert(pad.leftTrigger.isPressed ? .previousPart : .nextPart)
            }
            if pad.buttonB.isPressed { keys.insert(.back) }
            if pad.buttonX.isPressed { keys.insert(.difficulty) }
            if pad.leftShoulder.isPressed { keys.insert(.shorter) }
            if pad.rightShoulder.isPressed { keys.insert(.longer) }
            let prior = held
            held = keys
            if prior == nil { direction.requireNeutral() }
            if !keys.isEmpty {
                direction.waitForNewDirection(nav)
                guard let prior else { return }
                let edge = keys.subtracting(prior)
                if edge.count == 1, let key = edge.first { action(key) }
                return
            }
            if let step = direction.movement(x:nav.x,y:nav.y,time:ProcessInfo.processInfo.systemUptime) {
                if step.y != 0 { action(step.y < 0 ? .previous : .next) }
                else if editingLook { action(step.x < 0 ? .colourLeft : .colourRight) }
                else { action(step.x < 0 ? .previousMode : .mode) }
            }
        }
    }
}
