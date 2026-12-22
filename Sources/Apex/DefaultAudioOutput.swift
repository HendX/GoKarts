import AudioToolbox
import Foundation

struct PlaybackFailure: LocalizedError {
    let device: String
    let operation: String
    let status: OSStatus?
    var detail: String {
        guard let status else { return operation }
        if status == kAudioHardwareNotRunningError { return "\(operation) failed · device not running ('stop', \(status))" }
        return "\(operation) failed (\(status))"
    }
    var errorDescription: String? { device+" · "+detail }
    var canTrySystemOutput: Bool {
        (operation == "Start playback" && status == kAudioHardwareNotRunningError) || operation == "Waiting for first playback buffer"
    }
}

/// A system-default output unit pulls the same stereo mix directly. Some HDMI
/// devices reject starting a queue explicitly pinned to their device UID.
final class DefaultAudioOutput {
    private var unit: AudioComponentInstance?
    private let render: StereoRenderer
    private let meter: AudioPlaybackMeter
    private let ready = DispatchSemaphore(value:0)
    private var first = true // audio thread only

    init(render: @escaping StereoRenderer,meter: AudioPlaybackMeter) {
        self.render = render
        self.meter = meter
    }

    func fill(_ list: UnsafeMutablePointer<AudioBufferList>?,frames: UInt32) -> OSStatus {
        guard frames > 0 else { return noErr }
        guard let list, list.pointee.mNumberBuffers == 1,
              let data = list.pointee.mBuffers.mData, list.pointee.mBuffers.mNumberChannels == 2,
              Int(list.pointee.mBuffers.mDataByteSize) >= Int(frames)*2*MemoryLayout<Float>.size else {
            meter.buffer(peak:.zero,status:kAudio_ParamError)
            return kAudio_ParamError
        }
        let peak = render(data.assumingMemoryBound(to:Float.self),Int(frames))
        meter.buffer(peak:peak,status:noErr)
        if first { first = false; ready.signal() }
        return noErr
    }

    func start(device: AudioDeviceID,name: String) throws {
        func check(_ status: OSStatus,_ operation: String) throws {
            if status != noErr { throw PlaybackFailure(device:name,operation:operation,status:status) }
        }
        var desc = AudioComponentDescription(componentType:kAudioUnitType_Output,componentSubType:kAudioUnitSubType_DefaultOutput,
                                             componentManufacturer:kAudioUnitManufacturer_Apple,componentFlags:0,componentFlagsMask:0)
        guard let component = AudioComponentFindNext(nil,&desc) else {
            throw PlaybackFailure(device:name,operation:"System output unit unavailable",status:nil)
        }
        try check(AudioComponentInstanceNew(component,&unit),"Create system output")
        guard let unit else { throw PlaybackFailure(device:name,operation:"Missing system output instance",status:nil) }
        var format = MacAudioOutput.stereoFormat
        try check(AudioUnitSetProperty(unit,kAudioUnitProperty_StreamFormat,kAudioUnitScope_Input,0,&format,
                                       UInt32(MemoryLayout.size(ofValue:format))),"Set system output format")
        var callback = AURenderCallbackStruct(inputProc:{ context,_,_,_,frames,list in
            let output = Unmanaged<DefaultAudioOutput>.fromOpaque(context).takeUnretainedValue()
            return output.fill(list,frames:frames)
        },inputProcRefCon:Unmanaged.passUnretained(self).toOpaque())
        try check(AudioUnitSetProperty(unit,kAudioUnitProperty_SetRenderCallback,kAudioUnitScope_Input,0,&callback,
                                       UInt32(MemoryLayout.size(ofValue:callback))),"Install system output callback")
        try check(AudioUnitInitialize(unit),"Initialize system output")
        try check(AudioOutputUnitStart(unit),"Start system output")
        guard ready.wait(timeout:.now()+1.5) == .success else {
            throw PlaybackFailure(device:name,operation:"System output did not request samples",status:nil)
        }
        var actual = AudioDeviceID(kAudioObjectUnknown), size = UInt32(MemoryLayout.size(ofValue:actual))
        if AudioUnitGetProperty(unit,kAudioOutputUnitProperty_CurrentDevice,kAudioUnitScope_Global,0,&actual,&size) != noErr || actual == kAudioObjectUnknown {
            var address = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDefaultOutputDevice,mScope:kAudioObjectPropertyScopeGlobal,
                                                     mElement:kAudioObjectPropertyElementMain)
            size = UInt32(MemoryLayout.size(ofValue:actual))
            try check(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),&address,0,nil,&size,&actual),"Read default output")
        }
        guard actual == device else { throw PlaybackFailure(device:name,operation:"Default device changed during startup",status:nil) }
    }

    func stop() {
        if let unit {
            AudioOutputUnitStop(unit)
            AudioUnitUninitialize(unit)
            AudioComponentInstanceDispose(unit)
        }
        unit = nil
    }
}
