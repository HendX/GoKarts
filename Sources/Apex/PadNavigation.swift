import SwiftUI
import GameController
import RacingCore

struct PadState {
    var left = false, right = false, confirm = false, back = false, menu = false, view = false
    var lt = false, rt = false
    var upshift = false, downshift = false
    var x: Float = 0, y: Float = 0
    init() {}
    init(_ pad: GCExtendedGamepad, stickNavigation: Bool = true) {
        left = pad.leftShoulder.isPressed; right = pad.rightShoulder.isPressed
        lt = pad.leftTrigger.value > 0.55; rt = pad.rightTrigger.value > 0.55
        upshift = pad.buttonY.isPressed; downshift = pad.buttonX.isPressed
        confirm = pad.buttonA.isPressed; back = pad.buttonB.isPressed
        menu = pad.buttonMenu.isPressed; view = pad.buttonOptions?.isPressed == true
        x = pad.dpad.xAxis.value; y = pad.dpad.yAxis.value
        if stickNavigation && x == 0 && y == 0 { x = pad.leftThumbstick.xAxis.value; y = pad.leftThumbstick.yAxis.value }
    }
}

struct PadTarget: Equatable {
    let id: UUID, rect: CGRect, preferred: Bool
    var homeShot: HomeShot?
    var listIndex: Int?
    enum Catalogue: Equatable { case filter(selected: Bool), facet(NationalFacet), route }
    var catalogue: Catalogue?
    var primary = false
    var chosenVehicle = false
    var highlight: (() -> Void)? = nil
    let press: () -> Void
    var adjust: ((Int) -> Void)? = nil
    var adjustmentName: String? = nil
    var adjustmentRange: ClosedRange<Float>? = nil
    static func == (a: Self,b: Self) -> Bool { a.id == b.id && a.homeShot == b.homeShot && a.catalogue == b.catalogue && a.listIndex == b.listIndex && a.rect == b.rect && a.preferred == b.preferred && a.primary == b.primary && a.chosenVehicle == b.chosenVehicle && a.adjustmentName == b.adjustmentName && a.adjustmentRange == b.adjustmentRange }
}
struct Targets: PreferenceKey {
    static let defaultValue: [PadTarget] = []
    static func reduce(value: inout [PadTarget],nextValue: ()->[PadTarget]) { value += nextValue() }
}

@Observable final class PadNavigator {
    @ObservationIgnored var feedback: ((SoundCue) -> Void)?
    var focus: UUID? {
        didSet { if focus != oldValue { endAdjustment() } }
    }
    private(set) var editing: UUID?
    var focusedAdjustment: String? { targets.first { $0.id == focus }?.adjustmentName }
    @discardableResult func endAdjustment() -> Bool {
        guard editing != nil else { return false }
        editing = nil
        return true
    }
    var showPadHints = false
    var wheelHints = false
    // Buttons are rebuilt on a pop. Restore their order on stable pages,
    // leaving the track catalogue to restore its persistent site ID.
    @ObservationIgnored private var returnFocus: [GamePage:Int] = [:]
    @ObservationIgnored private var restoredIndex: Int?
    func changePage(from old: [GamePage], to pages: [GamePage]) {
        if let page = old.last, [.home,.settings,.vehicles,.assists].contains(page),
           pages.count > old.count, let i = targets.firstIndex(where:{ $0.id == focus }) {
            returnFocus[page] = i
        }
        targets = []
        focus = nil
        restoredIndex = pages.count < old.count ? pages.last.flatMap { returnFocus.removeValue(forKey:$0) } : nil
        if pages.isEmpty { returnFocus.removeAll() }
    }
    @ObservationIgnored private var targets: [PadTarget] = []
    @ObservationIgnored private var direction = SIMD2<Int>.zero
    @ObservationIgnored private var nextRepeat = 0.0
    func install(_ items: [PadTarget]) {
        targets = items
        if let i = restoredIndex, !items.isEmpty {
            restoredIndex = nil
            if items.indices.contains(i) { focus = items[i].id }
        }
        if !items.contains(where:{ $0.id == focus }) { focus = (items.first(where:\.preferred) ?? items.first)?.id }
    }
    @ObservationIgnored private var mouseAtNavigation: CGPoint?
    func hover(at id: UUID) {
        // Scrolling a row under a stationary pointer also emits hover events.
        // Leave D-pad focus alone until the mouse itself moves again.
        if let mouseAtNavigation, NSEvent.mouseLocation == mouseAtNavigation { return }
        mouseAtNavigation = nil
        if showPadHints { showPadHints = false }
        point(at:id)
    }
    func point(at id: UUID) {
        guard focus != id, let target = targets.first(where:{ $0.id == id }) else { return }
        focus = id
        target.highlight?()
        feedback?(.browse)
    }
    func focusPrimary() { if let target = targets.first(where:\.primary) { point(at:target.id) } }
    var homeShot: HomeShot { targets.first { $0.id == focus }?.homeShot ?? .trial }
    var focusedFrame: CGRect? { targets.first { $0.id == focus }?.rect }
    func activate() {
        guard let t = targets.first(where:{ $0.id == focus }) else { return }
        if t.adjust != nil {
            editing = editing == t.id ? nil : t.id
            feedback?(.confirm)
        } else { t.press() }
    }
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
        if editing == base.id, d.x != 0, let adjust = base.adjust {
            adjust(d.x)
            feedback?(.browse)
            return
        }
        endAdjustment()
        mouseAtNavigation = NSEvent.mouseLocation
        stepping = true
        defer { stepping = false }
        // Native scroll rows can be well outside the onscreen frame.
        // Move between groups by identity, including when the list is
        // filtered down to fewer rows than fit in the window.
        if base.listIndex != nil {
            if d.x < 0, let filter = targets.first(where:{ $0.catalogue == .filter(selected:true) }) {
                point(at:filter.id)
                return
            }
            if d.x > 0, let route = targets.first(where:{ $0.catalogue == .route }) {
                point(at:route.id)
                return
            }
        }
        if case .filter = base.catalogue, d.y < 0,
           let first = targets.first(where:{ $0.catalogue == .facet(.state) }) {
            point(at:first.id)
            return
        }
        if case .facet(let facet) = base.catalogue {
            if d.y > 0, let tab = targets.first(where:{ $0.catalogue == .filter(selected:true) }) {
                point(at:tab.id)
            } else if d.x != 0, let i = NationalFacet.allCases.firstIndex(of:facet),
                      NationalFacet.allCases.indices.contains(i+d.x),
                      let next = targets.first(where:{ $0.catalogue == .facet(NationalFacet.allCases[i+d.x]) }) {
                point(at:next.id)
            }
            return
        }
        if case .filter = base.catalogue, d.y > 0,
           let selection = targets.first(where:{ $0.listIndex != nil && $0.preferred }) {
            point(at:selection.id)
            return
        }
        if let index = base.listIndex, d.y != 0 {
            if let next = targets.first(where:{ $0.listIndex == index+d.y }) { point(at:next.id); return }
            if d.y > 0 { return }
        }
        // Garage shortcut independent of the number of weather or race
        // controls. Confirm a kart to return to the start button.
        if base.primary, d.x < 0, let kart = targets.first(where:\.chosenVehicle) {
            point(at:kart.id)
            return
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

private struct ChosenVehicle: EnvironmentKey { static let defaultValue = false }
private struct PadPrimary: EnvironmentKey { static let defaultValue = false }
private struct PadPreferred: EnvironmentKey { static let defaultValue = false }
private struct HighlightAction: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
private struct PadActive: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    fileprivate var chosenVehicle: Bool {
        get { self[ChosenVehicle.self] } set { self[ChosenVehicle.self] = newValue }
    }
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
private struct RacingTileKey: EnvironmentKey { static let defaultValue = false }
private struct RacingFocusKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var racingTile: Bool {
        get { self[RacingTileKey.self] }
        set { self[RacingTileKey.self] = newValue }
    }
    var racingFocus: Bool {
        get { self[RacingFocusKey.self] }
        set { self[RacingFocusKey.self] = newValue }
    }
}
private struct NavigableButton: View {
    @Environment(\.racingTile) private var tile
    let config: PrimitiveButtonStyleConfiguration, nav: PadNavigator
    @State private var id = UUID()
    @Environment(\.isEnabled) private var enabled
    @Environment(\.chosenVehicle) private var chosenVehicle
    @Environment(\.padPrimary) private var primary
    @Environment(\.padPreferred) private var preferred
    @Environment(\.highlightAction) private var highlight
    @Environment(\.padActive) private var active
    private func press() { nav.feedback?(.confirm); config.trigger() }
    var body: some View {
        Button(action:press) {
            let focus = active && enabled && (nav.focus == id || nav.focus == nil && preferred)
            if tile { config.label.environment(\.racingFocus,focus) }
            else { config.label.menuFocus(focus) }
        }.buttonStyle(.plain)
            .onContinuousHover { phase in
                if case .active = phase, active && enabled { nav.hover(at:id) }
            }
            .background(GeometryReader { g in
                Color.clear.preference(key:Targets.self,value:enabled ? [PadTarget(id:id,rect:g.frame(in:.named("padSurface")),preferred:preferred,primary:primary,chosenVehicle:chosenVehicle,highlight:highlight,press:press)] : [])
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
                .saturation(0).colorInvert().contrast(1.65).colorMultiply(.racingCream)
                .clipShape(RoundedRectangle(cornerRadius:4))
        } else { self }
    }
    func onMenuHighlight(_ action: @escaping () -> Void) -> some View { environment(\.highlightAction,action) }
    func garageSelection(_ selected: Bool) -> some View { environment(\.chosenVehicle,selected) }
    func catalogueTarget(_ role: PadTarget.Catalogue?) -> some View {
        transformPreference(Targets.self) { items in
            for index in items.indices { items[index].catalogue = role }
        }
    }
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
        if menu.last == .finish && d.y == 0 && d.x != 0 { changeReviewLap(d.x); return }
        let actions = eventMenuActions
        guard d.y != 0, let index = actions.firstIndex(of:selectedEventAction) else { return }
        selectedEventAction = actions[min(actions.count-1,max(0,index+d.y))]
    }

    func activateMenuItem() {
        if choosingEventAction { performEventAction(selectedEventAction) }
        else { nav.activate() }
    }

    func handlePad(_ pad: PadState,time: Double,dt: Float,wheelConfirm: Bool = false) {
        let prev = previousPad
        previousPad = pad
        if !pad.back { ignoreBackUntilRelease = false }
        if let studioCommand {
            if pad.back && !prev.back { studioCommand(.cancel) }
            else if pad.confirm && !prev.confirm { studioCommand(.equip) }
            else if pad.downshift && !prev.downshift { studioCommand(.rotate) }
            else if pad.upshift && !prev.upshift { studioCommand(.unlocks) }
            else if pad.left && !prev.left { studioCommand(.number(-1)) }
            else if pad.right && !prev.right { studioCommand(.number(1)) }
            else if abs(pad.y) > 0.55 && abs(prev.y) <= 0.55 { studioCommand(.part(pad.y > 0 ? -1 : 1)) }
            else if abs(pad.x) > 0.55 && abs(prev.x) <= 0.55 { studioCommand(.colour(pad.x > 0 ? 1 : -1)) }
            return
        }
        if !menu.isEmpty || panel != nil || settings {
            if pad.confirm || pad.menu || pad.back { nav.showPadHints = true }
            if bumperLean != 0 { bumperLean = 0 }
            if lookingBack { lookingBack = false }
            if !wheelConfirm && panel == nil && !settings && !pad.confirm && !pad.menu && !pad.back {
                let shoulder = pad.left == pad.right ? 0 : pad.left && !prev.left ? -1 : pad.right && !prev.right ? 1 : 0
                let trigger = pad.lt == pad.rt ? 0 : pad.lt && !prev.lt ? -1 : pad.rt && !prev.rt ? 1 : 0
                if shoulder != 0 || trigger != 0 {
                    switch menu.last {
                    case .home, .tracks:
                        nav.step(SIMD2(0,shoulder != 0 ? shoulder : trigger))
                        return
                    case .vehicles where features.electricOnly && eventMode == .race:
                        if shoulder != 0 {
                            let value = min(99,max(1,raceFormat.amount+shoulder))
                            raceFormat = raceFormat.timed ? .minutes(value) : .laps(value)
                        } else {
                            let levels = RaceDifficulty.allCases
                            let index = levels.firstIndex(of:raceDifficulty) ?? 0
                            raceDifficulty = levels[min(levels.count-1,max(0,index+trigger))]
                        }
                        return
                    default: break
                    }
                }
            }
            if let d = nav.movement(x:pad.x,y:pad.y,time:time) { moveMenuFocus(d) }
            if pad.back && !prev.back || pad.menu && !prev.menu {
                ignoreBackUntilRelease = pad.back
                if pad.menu && menu.first == .pause {
                    settings = false; panel = nil; resumeEvent()
                }
                else if settings { backFromControls() }
                else if panel != nil { panel = nil }
                else { menuBack() }
            } else if pad.confirm && !prev.confirm {
                // A wheel navigating the menu must never select a gamepad
                // or implicitly arm a different driving profile.
                if menu.last == .home && source == .keyboard && !wheelConfirm && !settings && panel == nil {
                    chooseInput(.gamepad)
                }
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
