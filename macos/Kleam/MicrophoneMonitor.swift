import CoreAudio
import Foundation

/// Watches whether any process is using the default input device.
/// Listeners read HAL properties only — this never opens the microphone,
/// so it does not require recording permission.
final class MicrophoneMonitor {
    var onChange: ((Bool) -> Void)?

    private let queue = DispatchQueue(label: "com.kleam.mac.microphone")
    private var started = false
    private var deviceID = AudioDeviceID(kAudioObjectUnknown)
    private var streamIDs: [AudioStreamID] = []
    private var watchingDefault = false
    private var watchingDevice = false
    private var published = false
    private var pending: Bool?
    private var generation = 0

    deinit {
        stop()
    }

    func start() {
        queue.sync {
            guard !started else { return }
            started = true
            bindDefaultDevice()
            rebindInput()
            settle(isMicrophoneInUse())
        }
    }

    func stop() {
        queue.sync {
            guard started else { return }
            started = false
            generation += 1
            pending = nil
            unbindInput()
            unbindDefaultDevice()
            published = false
        }
    }

    fileprivate func noteChange() {
        queue.async { [weak self] in
            guard let self, self.started else { return }
            self.rebindInput()
            self.settle(self.isMicrophoneInUse())
        }
    }

    private var context: UnsafeMutableRawPointer {
        Unmanaged.passUnretained(self).toOpaque()
    }

    private func bindDefaultDevice() {
        guard !watchingDefault else { return }
        var address = Self.defaultInputAddress
        let status = AudioObjectAddPropertyListener(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            microphoneMonitorListener,
            context
        )
        watchingDefault = status == noErr
    }

    private func unbindDefaultDevice() {
        guard watchingDefault else { return }
        var address = Self.defaultInputAddress
        _ = AudioObjectRemovePropertyListener(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            microphoneMonitorListener,
            context
        )
        watchingDefault = false
    }

    private func rebindInput() {
        let next = Self.defaultInputDevice()
        if next == deviceID { return }
        unbindInput()
        deviceID = next
        bindInput()
    }

    private func bindInput() {
        guard deviceID != kAudioObjectUnknown, !watchingDevice else { return }
        var running = Self.runningAddress
        let status = AudioObjectAddPropertyListener(
            deviceID,
            &running,
            microphoneMonitorListener,
            context
        )
        watchingDevice = status == noErr
        streamIDs = Self.inputStreams(deviceID)
        var active = Self.streamActiveAddress
        for stream in streamIDs {
            _ = AudioObjectAddPropertyListener(
                stream,
                &active,
                microphoneMonitorListener,
                context
            )
        }
    }

    private func unbindInput() {
        if watchingDevice {
            var running = Self.runningAddress
            _ = AudioObjectRemovePropertyListener(
                deviceID,
                &running,
                microphoneMonitorListener,
                context
            )
            watchingDevice = false
        }
        var active = Self.streamActiveAddress
        for stream in streamIDs {
            _ = AudioObjectRemovePropertyListener(
                stream,
                &active,
                microphoneMonitorListener,
                context
            )
        }
        streamIDs = []
        deviceID = AudioDeviceID(kAudioObjectUnknown)
    }

    /// `DeviceIsRunningSomewhere` is true for any I/O on the device, including
    /// Kleam's own output on a headset that is also the default input. Require
    /// an active input stream in that case so playing sounds does not self-mute.
    private func isMicrophoneInUse() -> Bool {
        guard deviceID != kAudioObjectUnknown else { return false }
        guard Self.deviceIsRunningSomewhere(deviceID) else { return false }
        if Self.hasOutput(deviceID) {
            return Self.hasActiveInputStream(deviceID)
        }
        return true
    }

    /// Wait until the new value is stable so Siri and dictation blips don't flicker.
    private func settle(_ inUse: Bool) {
        if inUse == published {
            pending = nil
            generation += 1
            return
        }
        if pending == inUse { return }
        pending = inUse
        generation += 1
        let token = generation
        queue.asyncAfter(deadline: .now() + Self.debounce) { [weak self] in
            guard let self, self.started, self.generation == token else { return }
            self.pending = nil
            self.published = inUse
            let callback = self.onChange
            DispatchQueue.main.async {
                callback?(inUse)
            }
        }
    }

    private static let debounce: TimeInterval = 1

    private static let defaultInputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    private static let runningAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    private static let streamActiveAddress = AudioObjectPropertyAddress(
        mSelector: kAudioStreamPropertyIsActive,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    private static func defaultInputDevice() -> AudioDeviceID {
        var address = defaultInputAddress
        var deviceID = AudioDeviceID()
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr else { return AudioDeviceID(kAudioObjectUnknown) }
        return deviceID
    }

    private static func deviceIsRunningSomewhere(_ device: AudioDeviceID) -> Bool {
        var address = runningAddress
        var running: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &running)
        return status == noErr && running != 0
    }

    private static func inputStreams(_ device: AudioDeviceID) -> [AudioStreamID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &dataSize) == noErr,
              dataSize > 0
        else {
            return []
        }
        let count = Int(dataSize) / MemoryLayout<AudioStreamID>.size
        var ids = [AudioStreamID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &dataSize, &ids) == noErr else {
            return []
        }
        return ids
    }

    private static func hasActiveInputStream(_ device: AudioDeviceID) -> Bool {
        inputStreams(device).contains { streamIsActive($0) }
    }

    private static func streamIsActive(_ stream: AudioStreamID) -> Bool {
        var address = streamActiveAddress
        var active: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(stream, &address, 0, nil, &size, &active)
        return status == noErr && active != 0
    }

    private static func hasOutput(_ device: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &dataSize) == noErr,
              dataSize > 0
        else {
            return false
        }
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: Int(dataSize),
            alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &dataSize, raw) == noErr else {
            return false
        }
        let buffers = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        for buffer in buffers {
            if buffer.mNumberChannels > 0 { return true }
        }
        return false
    }
}

private let microphoneMonitorListener: AudioObjectPropertyListenerProc = { _, _, _, clientData in
    guard let clientData else { return noErr }
    Unmanaged<MicrophoneMonitor>.fromOpaque(clientData).takeUnretainedValue().noteChange()
    return noErr
}
