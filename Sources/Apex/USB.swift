import AppKit
import IOKit
import IOKit.hid
import Observation
import RacingCore
import Foundation

/// USB inputs stay read-only except for explicitly tested R3 effects on
/// the device identified by the steering binding.
@Observable final class USB {
    enum Axis: String, CaseIterable { case turn = "Steer right", gas = "Throttle", brake = "Brake" }
    private struct Element {
        let device: IOHIDDevice
        let element: IOHIDElement
        let name: String
        let id: WheelAxisID
        func read() -> Float? {
            withUnsafeTemporaryAllocation(of: Unmanaged<IOHIDValue>.self, capacity: 1) { buffer -> Float? in
                guard IOHIDDeviceGetValue(device,element,buffer.baseAddress!) == kIOReturnSuccess else { return nil }
                let value = buffer[0].takeUnretainedValue()
                let lo = IOHIDElementGetLogicalMin(element), hi = IOHIDElementGetLogicalMax(element)
                return clamp(Float(IOHIDValueGetIntegerValue(value)-lo)/Float(hi-lo))
            }
        }
    }
    @ObservationIgnored private var manager: IOHIDManager?
    @ObservationIgnored private var baseline = [Float]()
    private var devices = Set<IOHIDDevice>()
    private var axes = [Element]()
    private var bindings = [Axis:AxisBinding]()
    private(set) var learning: Axis?
    var message = ""
    let feedback: WheelFeedback
    private(set) var reportDetails = ""
    private(set) var atRest = false
    private(set) var inputsValid = false
    @ObservationIgnored private(set) var lastPoll: FeedbackTiming.Poll?
    let menuButtons = WheelMenuInput()
    private let storage: UserDefaults?
    private var profile: WheelAxisProfile
    var hasSavedBindings: Bool { profile.savedCount > 0 }
    private(set) var menuDevice: IOHIDDevice?

    init(storage: UserDefaults? = nil, history: DiagnosticHistory = DiagnosticHistory()) {
        self.storage = storage
        profile = WheelAxisProfile(storage)
        feedback = WheelFeedback(storage:storage,history:history)
    }

    private func selectMenuDevice(_ device: IOHIDDevice?) {
        guard menuDevice !== device else { return }
        menuDevice = device
        func id(_ key: String) -> Int {
            guard let device else { return -1 }
            return (IOHIDDeviceGetProperty(device,key as CFString) as? NSNumber)?.intValue ?? -1
        }
        menuButtons.use(vendor:id(kIOHIDVendorIDKey),product:id(kIOHIDProductIDKey),storage:storage)
    }

    private func buttonChanged(_ value: IOHIDValue) {
        let e = IOHIDValueGetElement(value)
        let page = IOHIDElementGetUsagePage(e), usage = IOHIDElementGetUsage(e)
        guard page == 9 || (page == 1 && (usage == 0x39 || (0x90...0x93).contains(usage))),
              let device = menuDevice, knownDevice(IOHIDElementGetDevice(e)) === device else { return }
        menuButtons.receive(page:page,usage:usage,value:IOHIDValueGetIntegerValue(value),
                            minimum:IOHIDElementGetLogicalMin(e),maximum:IOHIDElementGetLogicalMax(e))
        if NSApp?.isActive != true { menuButtons.discardPending() }
    }

    private func inspectSteering() {
        reportDetails = ""
        guard let turn = bindings[.turn] else { feedback.unbind(); return }
        let axis = axes[turn.index], device = axis.device
        selectMenuDevice(device)
        func number(_ key: String) -> Int {
            (IOHIDDeviceGetProperty(device,key as CFString) as? NSNumber)?.intValue ?? -1
        }
        let vendor = number(kIOHIDVendorIDKey), product = number(kIOHIDProductIDKey)
        guard WheelPID.isR3(vendor:vendor,product:product),
              IOHIDDeviceGetProperty(device,kIOHIDTransportKey as CFString) as? String == "USB" else {
            feedback.unbind("Input only. Feedback requires a USB MOZA R3 in PC mode.")
            return
        }
        let page = IOHIDElementGetUsagePage(axis.element), usage = IOHIDElementGetUsage(axis.element)
        reportDetails = String(format:"R3 %04X:%04X · steering %04X:%04X",vendor,product,page,usage)
        guard (page == 1 && (usage == 0x30 || usage == 0x38)) || (page == 2 && usage == 0xc8),
              abs(turn.rest-0.5) < 0.08 else {
            feedback.unbind("Centre the R3 and remap Steer right. Expected a centred wheel axis.")
            return
        }
        let descriptor = IOHIDDeviceGetProperty(device,kIOHIDReportDescriptorKey as CFString) as? Data ??
            IORegistryEntryCreateCFProperty(IOHIDDeviceGetService(device),kIOHIDReportDescriptorKey as CFString,
                                            kCFAllocatorDefault,0)?.takeRetainedValue() as? Data
        guard let descriptor else { feedback.unbind("macOS did not expose the R3 report descriptor."); return }
        reportDetails += "\nHID descriptor: "+descriptor.map { String(format:"%02X",$0) }.joined()
        do {
            feedback.bind(try WheelPID(descriptor:Array(descriptor)),link:R3Transport(device:device),steering:axis.id,direction:turn.direction)
        } catch { feedback.unbind(error.localizedDescription) }
    }
    private func removed(_ device: IOHIDDevice) {
        guard let known = knownDevice(device), devices.remove(known) != nil else { return }
        let previous = bindings[.turn].map { axes[$0.index].device }
        if bindings.values.contains(where:{ axes[$0.index].device === known }) { feedback.suspend("USB disconnected") }
        axes.removeAll { $0.device === known }
        refreshBindings(previous:previous)
    }

    var bindingReport: String {
        let ids = axes.map(\.id)
        return USB.Axis.allCases.map { axis in
            axis.rawValue+" · "+profile.status(axis,available:ids,activeIndex:bindings[axis]?.index)+" · active "+String(bindings[axis] != nil)
        }.joined(separator:"\n")
    }

    // A keyboard or gamepad user may pick up the R3 to navigate to
    // Controls. Only match R3s here and never bind a drive effect.
    private var menusOnly = false
    func scan(menusOnly: Bool = false) {
        close()
        self.menusOnly = menusOnly
        let m = IOHIDManagerCreate(kCFAllocatorDefault,0)
        manager = m
        var match = [(1,4),(1,5),(1,8),(2,2)].map { page,usage in
            [kIOHIDDeviceUsagePageKey:page,kIOHIDDeviceUsageKey:usage]
        }
        if menusOnly { match.removeAll() }
        // Some firmware places the wheel collection behind a vendor interface.
        for product in [0x0005,0x0015] {
            match.append([kIOHIDVendorIDKey:0x346e,kIOHIDProductIDKey:product])
        }
        IOHIDManagerSetDeviceMatchingMultiple(m,match as CFArray)
        IOHIDManagerRegisterDeviceMatchingCallback(m,{ context,result,_,device in
            guard let context, result == kIOReturnSuccess else { return }
            Unmanaged<USB>.fromOpaque(context).takeUnretainedValue().matched(device)
        },Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerRegisterInputValueCallback(m,{ context,result,_,value in
            guard let context, result == kIOReturnSuccess else { return }
            Unmanaged<USB>.fromOpaque(context).takeUnretainedValue().buttonChanged(value)
        },Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerRegisterDeviceRemovalCallback(m,{ context,_,_,device in
            guard let context else { return }
            Unmanaged<USB>.fromOpaque(context).takeUnretainedValue().removed(device)
        },Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerScheduleWithRunLoop(m,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(m,0)
        message = profile.savedCount > 0 ? "Waiting for the wheel · saved controls retained." : "Waiting for a USB controller."
        if let connected = IOHIDManagerCopyDevices(m) as? Set<IOHIDDevice> {
            for device in connected { matched(device) }
        }
        if result != kIOReturnSuccess { message += " Some devices could not be opened." }
    }

    // Both the initial snapshot and the matching callback can deliver a
    // reference to the same registry service.
    private func knownDevice(_ device: IOHIDDevice) -> IOHIDDevice? {
        let service = IOHIDDeviceGetService(device)
        return devices.first {
            $0 == device || (service != 0 && service == IOHIDDeviceGetService($0))
        }
    }

    private func matched(_ device: IOHIDDevice) {
        guard manager != nil, knownDevice(device) == nil else { return }
        let previous = bindings[.turn].map { axes[$0.index].device }
        let name = IOHIDDeviceGetProperty(device,kIOHIDProductKey as CFString) as? String ?? "Controller"
        func number(_ key: String) -> Int? {
            (IOHIDDeviceGetProperty(device,key as CFString) as? NSNumber)?.intValue
        }
        let vendor = number(kIOHIDVendorIDKey) ?? -1, product = number(kIOHIDProductIDKey) ?? -1
        let location = number(kIOHIDLocationIDKey)
        let serial = IOHIDDeviceGetProperty(device,kIOHIDSerialNumberKey as CFString) as? String
        guard let all = IOHIDDeviceCopyMatchingElements(device,nil,0) as? [IOHIDElement] else { return }
        devices.insert(device)
        let elements = WheelAxisID.distinctOnDevice(all) { Int(IOHIDElementGetCookie($0)) }
        if elements.count < all.count { feedback.history.record("USB ignored \(all.count-elements.count) repeated element entries on one device") }
        for e in elements {
            let page = IOHIDElementGetUsagePage(e), usage = IOHIDElementGetUsage(e)
            guard IOHIDElementGetType(e).rawValue <= 3, !IOHIDElementIsRelative(e),
                  (page == 1 && (0x30...0x38).contains(usage)) || page == 2,
                  IOHIDElementGetLogicalMax(e)-IOHIDElementGetLogicalMin(e) >= 32 else { continue }
            let cookie = Int(IOHIDElementGetCookie(e))
            let id = WheelAxisID(vendor:vendor,product:product,serial:serial?.isEmpty == false ? serial : nil,
                                 location:location,page:Int(page),usage:Int(usage),cookie:cookie,
                                 minimum:IOHIDElementGetLogicalMin(e),maximum:IOHIDElementGetLogicalMax(e),reportID:Int(IOHIDElementGetReportID(e)))
            axes.append(Element(device:device,element:e,name:"\(name) · \(cookie)",id:id))
        }
        refreshBindings(previous:previous)
    }

    private func refreshBindings(previous: IOHIDDevice?) {
        learning = nil
        inputsValid = false
        atRest = false
        let bases = Set(axes.map(\.device)).filter { device in
            let vendor = IOHIDDeviceGetProperty(device,kIOHIDVendorIDKey as CFString) as? NSNumber
            let product = IOHIDDeviceGetProperty(device,kIOHIDProductIDKey as CFString) as? NSNumber
            return WheelPID.isR3(vendor:vendor?.intValue ?? -1,product:product?.intValue ?? -1)
        }
        if menusOnly {
            selectMenuDevice(bases.count == 1 ? bases.first : nil)
            return
        }
        bindings = profile.resolve(in:axes.map(\.id))
        let steeringDevice = bindings[.turn].map { axes[$0.index].device }
        selectMenuDevice(steeringDevice ?? (bases.count == 1 ? bases.first : nil))
        if previous !== steeringDevice { inspectSteering() }
        feedback.history.record("USB inventory · \(axes.count) axes · \(bindings.count)/\(profile.savedCount) saved bindings restored")
        message = profile.savedCount > 0 ? "Restored \(bindings.count) of \(profile.savedCount) saved wheel controls." :
            (axes.isEmpty ? "Waiting for a USB controller." : "\(axes.count) analogue axes found. Map one at a time.")
    }
    deinit { close() }
    func close() {
        feedback.unbind()
        reportDetails = ""
        inputsValid = false
        atRest = false
        if let manager {
            IOHIDManagerRegisterDeviceMatchingCallback(manager,nil,nil)
            IOHIDManagerRegisterInputValueCallback(manager,nil,nil)
            IOHIDManagerRegisterDeviceRemovalCallback(manager,nil,nil)
            IOHIDManagerUnscheduleFromRunLoop(manager,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
            feedback.finish(using:manager)
        }
        manager = nil
        selectMenuDevice(nil)
        devices.removeAll()
        axes = []
        bindings = [:]
        learning = nil
    }
    func cancelLearning() {
        learning = nil
        baseline.removeAll()
    }
    func learn(_ axis: Axis) {
        feedback.suspend("mapping controls")
        inputsValid = false
        atRest = false
        baseline = axes.map { $0.read() ?? .nan }
        learning = learning == axis ? nil : axis
    }
    func label(_ axis: Axis) -> String {
        if learning == axis { return "Move now…" }
        guard let binding = bindings[axis] else { return profile.status(axis,available:axes.map(\.id)) }
        return axes[binding.index].name
    }
    func read(setup: Bool) -> Controls {
        if let learning, setup {
            let samples = axes.map { $0.read() ?? .nan }
            if let binding = AxisBinding.learn(from:baseline,to:samples) {
                bindings = bindings.filter { $0.value.index != binding.index }
                bindings[learning] = binding
                profile.assign(learning,binding:binding,in:axes.map(\.id))
                self.learning = nil
                message = "Saved \(profile.savedCount) wheel controls."
                if learning == .turn || bindings[.turn] == nil { inspectSteering() }
            }
        }
        var valid = true
        func value(_ axis: Axis) -> Float {
            guard let map = bindings[axis], let v = axes[map.index].read(), v.isFinite else {
                valid = false
                return 0
            }
            return map.read(v,steering:axis == .turn,gain:1)
        }
        let start = ProcessInfo.processInfo.systemUptime
        let result = Controls(steering:value(.turn),gas:value(.gas),brake:value(.brake))
        inputsValid = valid && learning == nil
        lastPoll = inputsValid ? .init(start:start,end:ProcessInfo.processInfo.systemUptime) : nil
        if !inputsValid { feedback.suspend("USB input unavailable") }
        atRest = valid && learning == nil && abs(result.steering) < 0.04 && result.gas < 0.03 && result.brake < 0.03
        return result
    }
}
