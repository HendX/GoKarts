import Foundation
import Observation

/// Button usages are positive. The four hat directions have stable negative keys.
@Observable final class WheelMenuInput {
    private static let prompts = ["D-pad up", "D-pad right", "D-pad down", "D-pad left", "Select", "Back", "Pause"]
    private static let defaults = [-1, -2, -3, -4, 1, 2, 37]
    private var mapping = defaults
    private var draft: [Int]?
    @ObservationIgnored private var pressed = Set<Int>()
    @ObservationIgnored private var hat = Set<Int>()
    @ObservationIgnored private var waitForRelease = false
    @ObservationIgnored private var r3 = false
    @ObservationIgnored private var storage: UserDefaults?
    @ObservationIgnored private var key = ""
    @ObservationIgnored private var custom = false

    var prompt: String? { draft.map { "Press "+Self.prompts[$0.count]+" on the wheel" } }

    func use(vendor: Int, product: Int, storage: UserDefaults?) {
        self.storage = storage
        key = "apex.wheelMenu.\(vendor).\(product)"
        r3 = WheelPID.isR3(vendor:vendor,product:product)
        if let saved = storage?.array(forKey:key) as? [Int], saved.count == Self.prompts.count,
           Set(saved).count == saved.count, saved.allSatisfy({ (-4 ... -1).contains($0) || (1...65535).contains($0) }) {
            mapping = saved; custom = true
        } else { mapping = Self.defaults; custom = false }
        pressed = []; hat = []; waitForRelease = false; draft = nil
    }

    func startMapping() {
        draft = []
        waitForRelease = !pressed.isEmpty || !hat.isEmpty
    }

    func cancelMapping() {
        draft = nil
        waitForRelease = !pressed.isEmpty || !hat.isEmpty
    }

    func receive(page: UInt32, usage: UInt32, value: Int, minimum: Int, maximum: Int) {
        var keyDown: Int?
        if page == 1 && usage == 0x39 {
            let position = value-minimum
            let count = maximum-minimum+1
            let previous = hat
            hat.removeAll(keepingCapacity:true)
            if (count == 4 || count == 8), (0..<count).contains(position) {
                let octant = count == 4 ? position*2 : position
                hat.insert(-(1+octant/2))
                if octant % 2 == 1 { hat.insert(-(1+(octant/2+1)%4)) }
            }
            if hat.count == 1 && hat != previous { keyDown = hat.first }
        } else {
            let button: Int
            if page == 9 && (1...65535).contains(usage) { button = Int(usage) }
            else if page == 1 && (0x90...0x93).contains(usage) {
                button = [-1,-3,-2,-4][Int(usage-0x90)]
            } else { return }
            if value != 0 {
                if pressed.insert(button).inserted { keyDown = button }
            } else { pressed.remove(button) }
        }
        if pressed.isEmpty && hat.isEmpty { waitForRelease = false }
        guard var sequence = draft, !waitForRelease, let keyDown, !sequence.contains(keyDown) else { return }
        waitForRelease = true
        sequence.append(keyDown)
        if sequence.count < Self.prompts.count { draft = sequence; return }
        mapping = sequence
        custom = true
        storage?.set(sequence,forKey:key)
        draft = nil
    }

    var state: PadState {
        var pad = PadState()
        guard draft == nil && !waitForRelease else { return pad }
        func active(_ index: Int) -> Bool {
            let binding = mapping[index]
            if pressed.contains(binding) || hat.contains(binding) { return true }
            // The ES rim can report its D-pad as four face buttons in button mode.
            return r3 && !custom && index < 4 && pressed.contains(5+index)
        }
        pad.x = (active(1) ? 1 : 0) - (active(3) ? 1 : 0)
        pad.y = (active(0) ? 1 : 0) - (active(2) ? 1 : 0)
        pad.confirm = active(4); pad.back = active(5); pad.menu = active(6)
        return pad
    }
}
