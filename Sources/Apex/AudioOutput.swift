import Foundation
import AudioToolbox
import CoreAudio
import os

protocol AudioOutputRoute: AnyObject {
    func observeChanges(_ changed: @escaping () -> Void)
    func connect() throws -> String
    func stop()
}

/// Serialise hardware access across sound off/on as well as changes of device.
/// The render thread and the game loop never wait for this queue.
final class AudioOutputRecovery {
    private static let queue = DispatchQueue(label:"Apex.audio.output",qos:.userInitiated)
    private let history: DiagnosticHistory
    private let route: AudioOutputRoute
    private let stopped = OSAllocatedUnfairLock(initialState:false)
    private let testCue = OSAllocatedUnfairLock<(() -> Void)?>(initialState:nil)
    private var report: ((String,String) -> Void)?
    private var pending: DispatchWorkItem?
    private var failures = 0

    init(route: AudioOutputRoute, history: DiagnosticHistory = DiagnosticHistory()) { self.route = route; self.history = history }

    func start(_ report: @escaping (String,String) -> Void) {
        Self.queue.async { [self] in
            guard self.report == nil, !stopped.withLock({ $0 }) else { return }
            self.report = report
            route.observeChanges { [weak self] in
                Self.queue.async { [weak self] in self?.changed() }
            }
            _ = connect()
        }
    }

    func test(_ cue: @escaping () -> Void) {
        let alreadyRequested = testCue.withLock { pending in
            let hadCue = pending != nil
            pending = cue
            return hadCue
        }
        guard !alreadyRequested else { return }
        Self.queue.async { [self] in
            guard !stopped.withLock({ $0 }), pending == nil, testCue.withLock({ $0 != nil }) else { return }
            failures = 0
            _ = connect()
        }
    }

    func stop() {
        stopped.withLock { $0 = true }
        testCue.withLock { $0 = nil }
        Self.queue.async { [self] in
            guard report != nil else { return }
            report = nil
            pending?.cancel()
            pending = nil
            route.stop()
        }
    }

    private func changed() {
        // Coalesce output changes during HDMI negotiation. A stream
        // of configuration notices must neither postpone recovery nor defeat backoff.
        guard report != nil, pending == nil else { return }
        history.record("Audio device or format changed")
        failures = 0
        schedule(after:0.15)
    }

    private func connect() -> Bool {
        guard let report, !stopped.withLock({ $0 }) else { return false }
        pending?.cancel()
        pending = nil
        do {
            history.record("Audio open · attempt \(failures+1)")
            let name = try route.connect()
            guard !stopped.withLock({ $0 }) else { return false }
            failures = 0
            history.record("Playback active")
            DispatchQueue.main.async { report(name,"") }
            let cue = testCue.withLock { pending in
                let cue = pending
                pending = nil
                return cue
            }
            cue?()
            return true
        } catch {
            guard !stopped.withLock({ $0 }) else { return false }
            history.record("Audio · "+((error as? PlaybackFailure)?.detail ?? "Open failed (\((error as NSError).code))"))
            let message = error.localizedDescription
            DispatchQueue.main.async { report("",message) }
            if failures < 6 {
                schedule(after:0.25 * pow(2,Double(failures)))
                failures += 1
            } else { testCue.withLock { $0 = nil } }
            return false
        }
    }

    private func schedule(after delay: TimeInterval) {
        let work = DispatchWorkItem { [weak self] in _ = self?.connect() }
        pending = work
        Self.queue.asyncAfter(deadline:.now()+delay,execute:work)
    }
}

typealias StereoRenderer = (UnsafeMutablePointer<Float>,Int) -> SIMD2<Float>

/// Audio Queue converts the game's stereo PCM to the format of the selected
/// HAL device. Device discovery, startup and disposal stay off the game loop.
final class MacAudioOutput: AudioOutputRoute {
    private static let notifications = DispatchQueue(label:"Apex.audio.device-notifications")
    private let playback = DispatchQueue(label:"Apex.audio.playback",qos:.userInteractive)
    private static let system = AudioObjectID(kAudioObjectSystemObject)
    private var defaultOutput = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDefaultOutputDevice,
                                                        mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
    private var deviceListener: AudioObjectPropertyListenerBlock?
    private var formatDevice: AudioDeviceID?
    private var nominalRate = AudioObjectPropertyAddress(mSelector:kAudioDevicePropertyNominalSampleRate,
                                                        mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
    private var activeDevice: AudioDeviceID?
    private var activeRate: Double = 0
    private var selection = PlaybackSelection()
    private var stream: AudioQueueRef?
    private var systemOutput: DefaultAudioOutput?
    private let meter: AudioPlaybackMeter
    private let history: DiagnosticHistory
    private let makeRenderer: () -> StereoRenderer

    init(meter: AudioPlaybackMeter,history: DiagnosticHistory,makeRenderer: @escaping () -> StereoRenderer) {
        self.meter = meter
        self.history = history
        self.makeRenderer = makeRenderer
    }

    func observeChanges(_ changed: @escaping () -> Void) {
        let listener: AudioObjectPropertyListenerBlock = { _,_ in changed() }
        deviceListener = listener
        AudioObjectAddPropertyListenerBlock(Self.system,&defaultOutput,Self.notifications,listener)
    }

    private static func property(_ selector: AudioObjectPropertySelector, of device: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(mSelector:selector,mScope:kAudioObjectPropertyScopeGlobal,
                                                 mElement:kAudioObjectPropertyElementMain)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue:value))
        guard AudioObjectGetPropertyData(device,&address,0,nil,&size,&value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static var stereoFormat: AudioStreamBasicDescription {
        AudioStreamBasicDescription(mSampleRate:48_000,mFormatID:kAudioFormatLinearPCM,mFormatFlags:kAudioFormatFlagsNativeFloatPacked,
                                    mBytesPerPacket:8,mFramesPerPacket:1,mBytesPerFrame:8,mChannelsPerFrame:2,mBitsPerChannel:32,mReserved:0)
    }

    func connect() throws -> String {
        var device = AudioDeviceID(kAudioObjectUnknown), size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(Self.system,&defaultOutput,0,nil,&size,&device) == noErr,
              device != kAudioObjectUnknown, let uid = Self.property(kAudioDevicePropertyDeviceUID,of:device) else {
            closeStream()
            watchFormat(nil)
            meter.reset()
            throw PlaybackFailure(device:"macOS",operation:"Waiting for a sound output",status:nil)
        }
        let name = Self.property(kAudioObjectPropertyName,of:device) ?? "System output"
        var transport: UInt32 = 0, rate: Float64 = 0
        var addr = AudioObjectPropertyAddress(mSelector:kAudioDevicePropertyTransportType,mScope:kAudioObjectPropertyScopeGlobal,
                                              mElement:kAudioObjectPropertyElementMain)
        size = UInt32(MemoryLayout.size(ofValue:transport))
        AudioObjectGetPropertyData(device,&addr,0,nil,&size,&transport)
        size = UInt32(MemoryLayout.size(ofValue:rate))
        AudioObjectGetPropertyData(device,&nominalRate,0,nil,&size,&rate)
        let kind: String
        switch transport {
        case kAudioDeviceTransportTypeHDMI: kind = "HDMI"
        case kAudioDeviceTransportTypeDisplayPort: kind = "DisplayPort"
        case kAudioDeviceTransportTypeBuiltIn: kind = "Built-in"
        case kAudioDeviceTransportTypeUSB: kind = "USB"
        case kAudioDeviceTransportTypeBluetooth,kAudioDeviceTransportTypeBluetoothLE: kind = "Bluetooth"
        default: kind = String(format:"Transport 0x%08X",transport)
        }
        if activeDevice == device, rate == activeRate, meter.receivingAudio { return name }
        closeStream()
        watchFormat(device)
        meter.reset()
        var alive: UInt32 = 0, owner: pid_t = -1
        var address = AudioObjectPropertyAddress(mSelector:kAudioDevicePropertyDeviceIsAlive,mScope:kAudioObjectPropertyScopeGlobal,
                                                 mElement:kAudioObjectPropertyElementMain)
        size = UInt32(MemoryLayout.size(ofValue:alive))
        let knowsAlive = AudioObjectGetPropertyData(device,&address,0,nil,&size,&alive) == noErr
        address.mSelector = kAudioDevicePropertyHogMode
        size = UInt32(MemoryLayout.size(ofValue:owner))
        let knowsOwner = AudioObjectGetPropertyData(device,&address,0,nil,&size,&owner) == noErr
        let busy = knowsOwner && owner != -1 && owner != getpid()
        let details = String(format:"%@ · device %.0f Hz",kind,rate) +
            " · alive " + (knowsAlive ? String(alive != 0) : "unknown") +
            " · exclusive use by another app " + (knowsOwner ? String(busy) : "unknown")
        meter.select(route:details)
        history.record("Selected output · "+details)
        if knowsAlive && alive == 0 { throw PlaybackFailure(device:name,operation:"Waiting for audio device to come online",status:nil) }
        if busy { throw PlaybackFailure(device:name,operation:"Another app has exclusive use of this output",status:nil) }

        try selection.start(device:device,queue:{
            meter.select(path:"Audio Queue")
            try openQueue(uid:uid,name:name)
        },systemOutput:{
            meter.select(path:"System output unit")
            history.record("System output unit · requesting playback")
            let fallback = DefaultAudioOutput(render:makeRenderer(),meter:meter)
            do {
                try fallback.start(device:device,name:name)
                systemOutput = fallback
            } catch {
                fallback.stop()
                throw error
            }
        })
        activeDevice = device
        activeRate = rate
        history.record("Receiving playback buffers · "+kind)
        return name
    }

    /// Give the OS and device-change notifications a turn between failed starts.
    /// A slow HDMI driver can block each Core Audio start for ten seconds.
    struct PlaybackSelection {
        private var preferSystemDevice: AudioDeviceID?
        mutating func start(device: AudioDeviceID,queue: () throws -> Void,systemOutput: () throws -> Void) throws {
            if preferSystemDevice == device {
                preferSystemDevice = nil
                try systemOutput()
                preferSystemDevice = device
            } else {
                preferSystemDevice = nil
                do { try queue() } catch let error as PlaybackFailure where error.canTrySystemOutput {
                    preferSystemDevice = device
                    throw error
                }
            }
        }
    }

    private func openQueue(uid: String,name: String) throws {
        func check(_ status: OSStatus,_ operation: String) throws {
            if status != noErr { throw PlaybackFailure(device:name,operation:operation,status:status) }
        }
        let firstBuffer = DispatchSemaphore(value:0)
        // This flag belongs exclusively to the serial playback callback.
        var waiting = true
        let render = makeRenderer(), meter = self.meter
        var format = Self.stereoFormat, next: AudioQueueRef?
        let bytesPerFrame = format.mBytesPerFrame
        try check(AudioQueueNewOutputWithDispatchQueue(&next,&format,0,playback) { queue,buffer in
            let bytes = buffer.pointee.mAudioDataBytesCapacity
            let samples = buffer.pointee.mAudioData.assumingMemoryBound(to:Float.self)
            let peak = render(samples,Int(bytes/bytesPerFrame))
            buffer.pointee.mAudioDataByteSize = bytes
            let status = AudioQueueEnqueueBuffer(queue,buffer,0,nil)
            meter.buffer(peak:peak,status:status)
            if status == noErr && waiting {
                waiting = false
                firstBuffer.signal()
            }
        },"Create audio stream")
        guard let queue = next else { throw PlaybackFailure(device:name,operation:"No audio stream",status:nil) }
        do {
            let deviceUID = uid as CFString
            try withExtendedLifetime(deviceUID) {
                var ref = Unmanaged.passUnretained(deviceUID)
                try check(AudioQueueSetProperty(queue,kAudioQueueProperty_CurrentDevice,&ref,UInt32(MemoryLayout.size(ofValue:ref))),"Select output")
            }
            var layout = AudioChannelLayout()
            layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo
            try check(AudioQueueSetProperty(queue,kAudioQueueProperty_ChannelLayout,&layout,UInt32(MemoryLayout.size(ofValue:layout))),"Set stereo channels")
            for _ in 0..<3 {
                var allocated: AudioQueueBufferRef?
                let bytes = 512*bytesPerFrame
                try check(AudioQueueAllocateBuffer(queue,bytes,&allocated),"Allocate audio buffer")
                guard let buffer = allocated else { throw PlaybackFailure(device:name,operation:"No audio buffer",status:nil) }
                memset(buffer.pointee.mAudioData,0,Int(bytes))
                buffer.pointee.mAudioDataByteSize = bytes
                try check(AudioQueueEnqueueBuffer(queue,buffer,0,nil),"Queue audio buffer")
            }
            try check(AudioQueueSetParameter(queue,kAudioQueueParam_Volume,1),"Set playback volume")
            history.record("Audio Queue · requesting playback")
            try check(AudioQueueStart(queue,nil),"Start playback")
            guard firstBuffer.wait(timeout:.now()+1.5) == .success else {
                throw PlaybackFailure(device:name,operation:"Waiting for first playback buffer",status:nil)
            }
            stream = queue
        } catch {
            AudioQueueDispose(queue,true)
            throw error
        }
    }

    private func watchFormat(_ device: AudioDeviceID?) {
        guard device != formatDevice else { return }
        if let formatDevice, let deviceListener {
            AudioObjectRemovePropertyListenerBlock(formatDevice,&nominalRate,Self.notifications,deviceListener)
        }
        formatDevice = nil
        if let device, let deviceListener,
           AudioObjectAddPropertyListenerBlock(device,&nominalRate,Self.notifications,deviceListener) == noErr { formatDevice = device }
    }

    private func closeStream() {
        activeDevice = nil
        systemOutput?.stop()
        systemOutput = nil
        if let stream { AudioQueueDispose(stream,true) }
        stream = nil
    }

    func stop() {
        closeStream()
        watchFormat(nil)
        if let deviceListener {
            AudioObjectRemovePropertyListenerBlock(Self.system,&defaultOutput,Self.notifications,deviceListener)
        }
        deviceListener = nil
    }
}
