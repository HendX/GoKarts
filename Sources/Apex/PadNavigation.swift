import SwiftUI
import GameController
import RacingCore

struct PadState {
    var left = false, right = false, confirm = false, back = false, menu = false, view = false
    var upshift = false, downshift = false
    var x: Float = 0, y: Float = 0
    init() {}
    init(_ pad: GCExtendedGamepad) {
        left = pad.leftShoulder.isPressed; right = pad.rightShoulder.isPressed
        upshift = pad.buttonY.isPressed; downshift = pad.buttonX.isPressed
        confirm = pad.buttonA.isPressed; back = pad.buttonB.isPressed
        menu = pad.buttonMenu.isPressed; view = pad.buttonOptions?.isPressed == true
        x = pad.dpad.xAxis.value; y = pad.dpad.yAxis.value
        if x == 0 && y == 0 { x = pad.leftThumbstick.xAxis.value; y = pad.leftThumbstick.yAxis.value }
    }
}

struct PadTarget: Equatable {
    let id: UUID, rect: CGRect, preferred: Bool
    var listIndex: Int?
    var primary = false
    var highlight: (() -> Void)? = nil
    let press: () -> Void
    static func == (a: Self,b: Self) -> Bool { a.id == b.id && a.listIndex == b.listIndex && a.rect == b.rect && a.preferred == b.preferred && a.primary == b.primary }
}
struct Targets: PreferenceKey {
    static let defaultValue: [PadTarget] = []
    static func reduce(value: inout [PadTarget],nextValue: ()->[PadTarget]) { value += nextValue() }
}

@Observable final class PadNavigator {
    @ObservationIgnored var feedback: ((SoundCue) -> Void)?
    var focus: UUID?
    var showPadHints = false
    @ObservationIgnored private var targets: [PadTarget] = []
    @ObservationIgnored private var direction = SIMD2<Int>.zero
    @ObservationIgnored private var nextRepeat = 0.0
    func install(_ items: [PadTarget]) {
        targets = items
        if !items.contains(where:{ $0.id == focus }) { focus = (items.first(where:\.preferred) ?? items.first)?.id }
    }
    @ObservationIgnored private var mouseAtNavigation: CGPoint?
    func hover(at id: UUID) {
        // Scrolling a row under a stationary pointer also emits hover events.
        // Leave D-pad focus alone until the mouse itself moves again.
        if let mouseAtNavigation, NSEvent.mouseLocation == mouseAtNavigation { return }
        mouseAtNavigation = nil
        point(at:id)
    }
    func point(at id: UUID) {
        guard focus != id, let target = targets.first(where:{ $0.id == id }) else { return }
        focus = id
        target.highlight?()
        feedback?(.browse)
    }
    func focusPrimary() { if let target = targets.first(where:\.primary) { point(at:target.id) } }
    var focusedFrame: CGRect? { targets.first { $0.id == focus }?.rect }
    func activate() { targets.first { $0.id == focus }?.press() }
    private func dominantDirection(x: Float,y: Float) -> SIMD2<Int> {
        guard max(abs(x),abs(y)) > 0.55 else { return .zero }
        return abs(x) > abs(y) ? SIMD2(x > 0 ? 1 : -1,0) : SIMD2(0,y > 0 ? -1 : 1)
    }
    func waitForNewDirection(_ pad: PadState) {
        direction = dominantDirection(x:pad.x,y:pad.y)
        nextRepeat = .infinity
    }
    func movement(x: Float,y: Float,time: Double) -> SIMD2<Int>? {
        let d = dominantDirection(x:x,y:y)
        guard d != .zero else { direction = .zero; return nil }
        guard d != direction || time >= nextRepeat else { return nil }
        showPadHints = true
        nextRepeat = time+(d == direction ? 0.14 : 0.36)
        direction = d
        return d
    }
    @ObservationIgnored private(set) var stepping = false
    func step(_ d: SIMD2<Int>) {
        guard let base = targets.first(where:{ $0.id == focus }) else { return }
        mouseAtNavigation = NSEvent.mouseLocation
        stepping = true
        defer { stepping = false }
        if let index = base.listIndex, d.y != 0 {
            if let next = targets.first(where:{ $0.listIndex == index+d.y }) { point(at:next.id); return }
            if d.y > 0 { return }
        }
        var best: PadTarget?, score = CGFloat.infinity, bestAligned = false
        for item in targets where item.id != base.id {
            if d.x != 0, base.listIndex != nil, item.listIndex != nil { continue }
            if base.listIndex == nil, item.listIndex != nil, !item.preferred { continue }
            let dx = item.rect.midX-base.rect.midX, dy = item.rect.midY-base.rect.midY
            let forward = dx*CGFloat(d.x)+dy*CGFloat(d.y)
            let across = abs(d.x == 0 ? dx : dy)
            guard forward > 1 else { continue }
            // A wide button shares a column with both tiles beneath it.
            // Penalise the gap between their edges, including a small centre
            // bias to keep the same column when two targets share a row.
            let span = d.x == 0 ? base.rect.width+item.rect.width : base.rect.height+item.rect.height
            let aligned = across < span/2
            let candidate = forward+max(0,across-span/2)*3+across*0.01
            if best == nil || (aligned && !bestAligned) || (aligned == bestAligned && candidate < score) {
                best = item; score = candidate; bestAligned = aligned
            }
        }
        if let best { point(at:best.id) }
    }
}

private struct PadPrimary: EnvironmentKey { static let defaultValue = false }
private struct PadPreferred: EnvironmentKey { static let defaultValue = false }
private struct HighlightAction: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
private struct PadActive: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    fileprivate var padPrimary: Bool {
        get { self[PadPrimary.self] } set { self[PadPrimary.self] = newValue }
    }
    fileprivate var highlightAction: (() -> Void)? {
        get { self[HighlightAction.self] } set { self[HighlightAction.self] = newValue }
    }
    fileprivate var padActive: Bool {
        get { self[PadActive.self] } set { self[PadActive.self] = newValue }
    }
    fileprivate var padPreferred: Bool {
        get { self[PadPreferred.self] } set { self[PadPreferred.self] = newValue }
    }
}
private struct NavigableButton: View {
    let config: PrimitiveButtonStyleConfiguration, nav: PadNavigator
    @State private var id = UUID()
    @Environment(\.isEnabled) private var enabled
    @Environment(\.padPrimary) private var primary
    @Environment(\.padPreferred) private var preferred
    @Environment(\.highlightAction) private var highlight
    @Environment(\.padActive) private var active
    private func press() { nav.feedback?(.confirm); config.trigger() }
    var body: some View {
        Button(action:press) {
            config.label.menuFocus(active && enabled && (nav.focus == id || nav.focus == nil && preferred))
        }.buttonStyle(.plain)
            .onContinuousHover { phase in
                if case .active = phase, active && enabled { nav.hover(at:id) }
            }
            .background(GeometryReader { g in
                Color.clear.preference(key:Targets.self,value:enabled ? [PadTarget(id:id,rect:g.frame(in:.named("padSurface")),preferred:preferred,primary:primary,highlight:highlight,press:press)] : [])
            })
    }
}
private struct PadButtonStyle: PrimitiveButtonStyle {
    let nav: PadNavigator
    func makeBody(configuration: Configuration) -> some View { NavigableButton(config:configuration,nav:nav) }
}
extension View {
    /// Re-ink the entire label so icons, selected marks and secondary text
    /// remain legible on the solid focus tile, including custom menu rows.
    @ViewBuilder func menuFocus(_ focused: Bool) -> some View {
        if focused {
            self.background(Color.base).compositingGroup()
                .saturation(0).colorInvert().contrast(1.65).colorMultiply(.acid)
                .clipShape(RoundedRectangle(cornerRadius:8))
        } else { self }
    }
    func onMenuHighlight(_ action: @escaping () -> Void) -> some View { environment(\.highlightAction,action) }
    func padPrimary() -> some View { environment(\.padPrimary,true) }
    func padPreferred(_ preferred: Bool = true) -> some View { environment(\.padPreferred,preferred) }
    func padSurface(_ nav: PadNavigator, active: @autoclosure @escaping () -> Bool = true) -> some View {
        let enabled = active()
        return buttonStyle(PadButtonStyle(nav:nav)).environment(\.padActive,enabled).coordinateSpace(name:"padSurface")
            .transformPreference(Targets.self) { if !enabled { $0 = [] } }
            .onPreferenceChange(Targets.self) { if active() { nav.install($0) } }
    }
}
extension Session {
    private var choosingEventAction: Bool {
        !settings && panel == nil && (menu.last == .pause || menu.last == .finish)
    }

    func moveMenuFocus(_ d: SIMD2<Int>) {
        guard choosingEventAction else { nav.step(d); return }
        let actions = eventMenuActions
        guard d.y != 0, let index = actions.firstIndex(of:selectedEventAction) else { return }
        selectedEventAction = actions[min(actions.count-1,max(0,index+d.y))]
    }

    func activateMenuItem() {
        if choosingEventAction { performEventAction(selectedEventAction) }
        else { nav.activate() }
    }

    func handlePad(_ pad: PadState,time: Double,dt: Float) {
        let prev = previousPad
        previousPad = pad
        if !pad.back { ignoreBackUntilRelease = false }
        if !menu.isEmpty || panel != nil || settings {
            if bumperLean != 0 { bumperLean = 0 }
            if lookingBack { lookingBack = false }
            if let d = nav.movement(x:pad.x,y:pad.y,time:time) { moveMenuFocus(d) }
            if pad.back && !prev.back || pad.menu && !prev.menu {
                ignoreBackUntilRelease = pad.back
                if pad.menu && menu.first == .pause {
                    settings = false; panel = nil; resumeEvent()
                }
                else if settings { settings = false }
                else if panel != nil { panel = nil }
                else { menuBack() }
            } else if pad.confirm && !prev.confirm {
                if menu.last == .home && source == .keyboard { chooseInput(.gamepad) }
                nav.showPadHints = true
                activateMenuItem()
            }
            return
        }
        guard source == .gamepad || source == .usb else { return }
        if pad.menu && !prev.menu { nav.showPadHints = true; pauseMenu(); return }
        if !running && onTrack {
            if let d = nav.movement(x:pad.x,y:pad.y,time:time) { moveMenuFocus(d) }
            if pad.confirm && !prev.confirm { nav.showPadHints = true; nav.activate(); return }
        }
        // The same mapped up direction navigates menus and cycles cameras
        // on track. A held direction from a menu must be released first.
        if source == .usb {
            if running && onTrack && pad.y > 0.55 && prev.y <= 0.55 {
                if let lab { lab.camera = lab.camera == .driver ? .chase : .driver } else { changeCamera() }
            }
            return
        }
        if running && vehicle == .formula || lab?.active == true {
            let step = pad.upshift && !prev.upshift ? 1 : pad.downshift && !prev.downshift ? -1 : 0
            if step != 0 {
                if let lab { lab.run.shift(step) }
                else { let speed = drive.pose.speed; drive.formula?.shift(step,speed:speed) }
            }
        }
        if pad.view && !prev.view {
            if let lab { lab.camera = lab.camera == .driver ? .chase : .driver } else { changeCamera() }
        }
        lookingBack = pad.back && !ignoreBackUntilRelease && running && practice == nil && study == nil
        if pad.left == pad.right || vehicle == .formula || lab != nil { bumperLean = 0 }
        else {
            let sign: Float = pad.right ? 1 : -1
            bumperLean = sign*min(1,max(0,bumperLean*sign)+max(0,dt)/0.7)
            if driving { posture = .neutral }
        }
    }
}
