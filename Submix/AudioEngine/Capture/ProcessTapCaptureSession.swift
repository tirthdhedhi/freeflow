import AudioToolbox
import CoreAudio
import Foundation

final class ProcessTapCaptureSession {
    private(set) var format = AudioStreamBasicDescription()

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var overloadListener: AudioObjectPropertyListenerBlock?
    private var ioProcID: AudioDeviceIOProcID?
    private let counters = RealtimeAudioCounters()
    private var outputGain: RealtimeOutputGain?
    private var outputChannelMap: [Int] = []
    private var outputChannelRanges: [String: Range<Int>] = [:]
    private var gainProcessor: RealtimeGainProcessor?
    private var started = false

    deinit {
        stop()
    }

    func start(selection: AudioCaptureSelection, equalizer: [Double] = Array(repeating: 0, count: 10), initialGain: Double = 1, muted: Bool = false, outputVolumes: [String: Double] = [:]) throws {
        guard !started,
              selection.processObjectID != kAudioObjectUnknown,
              !selection.outputDeviceUID.isEmpty
        else { throw AudioCaptureFailure.invalidSelection }

        counters.reset()

        let tapDescription = CATapDescription(
            stereoMixdownOfProcesses: [selection.processObjectID]
        )
        tapDescription.name = "Submix \(selection.processID)"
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
            gainProcessor.setEqualizer(equalizer, sampleRate: format.mSampleRate)
            self.gainProcessor = gainProcessor
            let allDevices: [AudioObjectID] = try CoreAudioPropertyReader.array(
                objectID: AudioObjectID(kAudioObjectSystemObject), selector: kAudioHardwarePropertyDevices)
            var channelGains: [Double] = []
            for uid in [selection.outputDeviceUID] + selection.additionalOutputDeviceUIDs {
                guard let device = allDevices.first(where: {
                    (try? CoreAudioPropertyReader.string(objectID: $0, selector: kAudioDevicePropertyDeviceUID)) == uid
                }) else { throw AudioCaptureFailure.invalidSelection }
                let count = try CoreAudioPropertyReader.outputChannelCount(deviceID: device)
                guard count > 0, channelGains.count + count <= 128 else { throw AudioCaptureFailure.unsupportedFormat }
                outputChannelRanges[uid] = channelGains.count..<(channelGains.count + count)
                outputChannelMap.append(contentsOf: (0..<count).map { $0 % max(1, Int(format.mChannelsPerFrame)) })
                channelGains.append(contentsOf: repeatElement(outputVolumes[uid] ?? 1, count: count))
            }
            outputGain = RealtimeOutputGain(initialGains: channelGains)
            try createAggregateDevice(outputDeviceUID: selection.outputDeviceUID, additionalUIDs: selection.additionalOutputDeviceUIDs, tapUUID: tapDescription.uuid)
            try waitForAggregateDeviceToBecomeAlive()
            installOverloadDiagnostics()
            try validateRenderFormat()
            try createIOProc()
            try check(AudioDeviceStart(aggregateDeviceID, ioProcID), operation: "Start capture I/O")
            started = true
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        if let overloadListener, aggregateDeviceID != kAudioObjectUnknown {
            var address = AudioObjectPropertyAddress(mSelector: kAudioDeviceProcessorOverload,
                mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            AudioObjectRemovePropertyListenerBlock(aggregateDeviceID, &address, .main, overloadListener)
            self.overloadListener = nil
        }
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
        outputGain = nil
        outputChannelRanges.removeAll()
        outputChannelMap.removeAll()
    }

    func setEqualizer(_ bands: [Double]) {
        gainProcessor?.setEqualizer(bands, sampleRate: format.mSampleRate)
    }
    func setGain(_ gain: Double, muted: Bool) {
        gainProcessor?.setGain(gain, muted: muted)
    }

    func setOutputVolumes(_ values: [String: Double]) {
        for (uid, channels) in outputChannelRanges { outputGain?.setGain(values[uid] ?? 1, channels: channels) }
    }

    func statistics() -> AudioCaptureStatistics {
        let snapshot = counters.snapshot()
        return AudioCaptureStatistics(
            callbackCount: snapshot.callbackCount,
            frameCount: snapshot.frameCount,
            sampleRate: format.mSampleRate,
            channelCount: format.mChannelsPerFrame,
            peak: gainProcessor?.peak ?? 0,
            clippedSamples: gainProcessor?.clippedSamples ?? 0,
            renderOverloads: counters.overloads
        )
    }

    private func createAggregateDevice(outputDeviceUID: String, additionalUIDs: [String], tapUUID: UUID) throws {
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Submix Private Capture",
            kAudioAggregateDeviceUIDKey: "dev.tirthdhedhi.submix.capture.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            // The render callback fans out into each device's channel range.
            // Preserve those ranges instead of collapsing them into stacked stereo.
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: false,
            kAudioAggregateDeviceMainSubDeviceKey: outputDeviceUID,
            kAudioAggregateDeviceClockDeviceKey: outputDeviceUID,
            kAudioAggregateDeviceSubDeviceListKey: ([outputDeviceUID] + additionalUIDs).enumerated().map { index, uid in
                [kAudioSubDeviceUIDKey: uid,
                 kAudioSubDeviceDriftCompensationKey: index != 0,
                 kAudioSubDeviceDriftCompensationQualityKey: kAudioAggregateDriftCompensationMaxQuality] as [String: Any]
            },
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

    private func installOverloadDiagnostics() {
        let counters = counters
        let listener: AudioObjectPropertyListenerBlock = { _, _ in counters.recordOverload() }
        var address = AudioObjectPropertyAddress(mSelector: kAudioDeviceProcessorOverload,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        if AudioObjectAddPropertyListenerBlock(aggregateDeviceID, &address, .main, listener) == noErr {
            overloadListener = listener
        }
    }

    private func validateRenderFormat() throws {
        let streams: [AudioObjectID] = try CoreAudioPropertyReader.array(
            objectID: aggregateDeviceID, selector: kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeOutput)
        var channels = 0
        for stream in streams {
            let output: AudioStreamBasicDescription = try CoreAudioPropertyReader.value(
                objectID: stream, as: AudioStreamBasicDescription.self, selector: kAudioStreamPropertyVirtualFormat)
            guard output.mFormatID == kAudioFormatLinearPCM,
                  output.mFormatFlags & kAudioFormatFlagIsFloat != 0,
                  output.mBitsPerChannel == format.mBitsPerChannel else { throw AudioCaptureFailure.unsupportedFormat }
            channels += Int(output.mChannelsPerFrame)
        }
        guard channels == outputChannelMap.count else { throw AudioCaptureFailure.unsupportedFormat }
    }

    private func createIOProc() throws {
        let counters = counters
        guard let gainProcessor, let outputGain else { throw AudioCaptureFailure.unsupportedFormat }
        let bytesPerSample = format.mBitsPerChannel / 8
        let outputChannelMap = outputChannelMap
        let bits = format.mBitsPerChannel
        let tapChannelCount = Int(format.mChannelsPerFrame)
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
                counters: counters,
                sourceChannelCount: tapChannelCount,
                outputChannelMap: outputChannelMap
            )
            let renderedFrames = UnsafeMutableAudioBufferListPointer(outputData).reduce(UInt32.max) {
                min($0, $1.mDataByteSize / max(1, bytesPerSample * $1.mNumberChannels))
            }
            if renderedFrames != UInt32.max {
                gainProcessor.process(outputData, frameCount: renderedFrames)
                outputGain.process(outputData, frames: renderedFrames, bits: bits)
            }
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
