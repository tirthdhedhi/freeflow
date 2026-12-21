import AudioToolbox
import CoreAudio
import Foundation

final class ProcessTapCaptureSession {
    private(set) var format = AudioStreamBasicDescription()

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private let counters = RealtimeAudioCounters()
    private var gainProcessor: RealtimeGainProcessor?
    private var started = false

    deinit {
        stop()
    }

    func start(selection: AudioCaptureSelection, initialGain: Double = 1, muted: Bool = false) throws {
        guard !started,
              selection.processObjectID != kAudioObjectUnknown,
              !selection.outputDeviceUID.isEmpty
        else { throw AudioCaptureFailure.invalidSelection }

        counters.reset()

        let tapDescription = CATapDescription(
            stereoMixdownOfProcesses: [selection.processObjectID]
        )
        tapDescription.name = "FreeFlow \(selection.processID)"
        tapDescription.uuid = UUID()
        tapDescription.isPrivate = true
        tapDescription.muteBehavior = .muted

        var createdTap = AudioObjectID(kAudioObjectUnknown)
        try check(AudioHardwareCreateProcessTap(tapDescription, &createdTap), operation: "Create process tap")
        tapID = createdTap

        do {
            format = try CoreAudioPropertyReader.value(objectID: tapID, as: AudioStreamBasicDescription.self, selector: kAudioTapPropertyFormat)
            guard let gainProcessor = RealtimeGainProcessor(format: format, initialGain: muted ? 0 : initialGain) else {
                throw AudioCaptureFailure.unsupportedFormat
            }
            self.gainProcessor = gainProcessor
            try createAggregateDevice(outputDeviceUID: selection.outputDeviceUID, tapUUID: tapDescription.uuid)
            try waitForAggregateDeviceToBecomeAlive()
            try createIOProc()
            try check(AudioDeviceStart(aggregateDeviceID, ioProcID), operation: "Start capture I/O")
            started = true
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        if aggregateDeviceID != kAudioObjectUnknown, let ioProcID {
            if started { AudioDeviceStop(aggregateDeviceID, ioProcID) }
            AudioDeviceDestroyIOProcID(aggregateDeviceID, ioProcID)
            self.ioProcID = nil
        }
        started = false
        if aggregateDeviceID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateDeviceID)
            aggregateDeviceID = kAudioObjectUnknown
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = kAudioObjectUnknown
        }
        gainProcessor = nil
    }

    func setGain(_ gain: Double, muted: Bool) {
        gainProcessor?.setGain(gain, muted: muted)
    }

    func statistics() -> AudioCaptureStatistics {
        let snapshot = counters.snapshot()
        return AudioCaptureStatistics(
            callbackCount: snapshot.callbackCount,
            frameCount: snapshot.frameCount,
            sampleRate: format.mSampleRate,
            channelCount: format.mChannelsPerFrame
        )
    }

    private func createAggregateDevice(outputDeviceUID: String, tapUUID: UUID) throws {
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "FreeFlow Private Capture",
            kAudioAggregateDeviceUIDKey: "dev.tirthdhedhi.freeflow.capture.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: false,
            kAudioAggregateDeviceMainSubDeviceKey: outputDeviceUID,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputDeviceUID]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: tapUUID.uuidString,
                kAudioSubTapDriftCompensationKey: true,
                kAudioSubTapDriftCompensationQualityKey: kAudioAggregateDriftCompensationMaxQuality
            ]]
        ]
        var createdDevice = AudioObjectID(kAudioObjectUnknown)
        try check(
            AudioHardwareCreateAggregateDevice(description as CFDictionary, &createdDevice),
            operation: "Create private aggregate device"
        )
        aggregateDeviceID = createdDevice
    }

    private func waitForAggregateDeviceToBecomeAlive() throws {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsAlive,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        for _ in 0..<30 {
            var isAlive: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            let status = AudioObjectGetPropertyData(aggregateDeviceID, &address, 0, nil, &size, &isAlive)
            if status == noErr, isAlive != 0 { return }
            Thread.sleep(forTimeInterval: 0.1)
        }
        throw AudioCaptureFailure.coreAudio(
            operation: "Wait for capture device",
            status: kAudioHardwareNotRunningError
        )
    }

    private func createIOProc() throws {
        let counters = counters
        guard let gainProcessor else { throw AudioCaptureFailure.unsupportedFormat }
        let bytesPerSample = format.mBitsPerChannel / 8
        let bytesPerFrame = format.mBytesPerFrame
        var createdIOProc: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcIDWithBlock(&createdIOProc, aggregateDeviceID, nil) {
            _, inputData, _, outputData, _ in
            for buffer in UnsafeMutableAudioBufferListPointer(outputData) {
                guard let data = buffer.mData else { continue }
                memset(data, 0, Int(buffer.mDataByteSize))
            }
            RealtimeAudioPassThrough.copy(
                input: inputData,
                output: outputData,
                bytesPerSample: bytesPerSample,
                counters: counters
            )
            gainProcessor.process(outputData, frameCount: inputData.pointee.mBuffers.mDataByteSize / max(1, bytesPerFrame))
        }
        try check(status, operation: "Create capture I/O callback")
        guard let createdIOProc else {
            throw AudioCaptureFailure.coreAudio(
                operation: "Create capture I/O callback",
                status: kAudioHardwareUnspecifiedError
            )
        }
        ioProcID = createdIOProc
    }

    private func check(_ status: OSStatus, operation: String) throws {
        guard status != kAudioDevicePermissionsError else { throw AudioCaptureFailure.permissionDenied }
        guard status == noErr else { throw AudioCaptureFailure.coreAudio(operation: operation, status: status) }
    }
}
