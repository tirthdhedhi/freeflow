#!/bin/zsh
set -euo pipefail
repo_root="${0:A:h:h}"
benchmark_dir=$(mktemp -d /tmp/freeflow-benchmark.XXXXXX)
trap 'rm -rf "$benchmark_dir"' EXIT
cat > "$benchmark_dir/main.swift" <<'SWIFT'
import AudioToolbox
import Foundation
let iterations = 10000
let frames: UInt32 = 256
let samples = UnsafeMutablePointer<Float>.allocate(capacity: Int(frames) * 2)
samples.initialize(repeating: 0.25, count: Int(frames) * 2)
defer { samples.deallocate() }
var audio = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: frames * 8, mData: samples))
let gain = RealtimeGainProcessor(sampleFormat: .float32)
let output = RealtimeOutputGain(initialGains: [1, 1])!
var durations = [UInt64](repeating: 0, count: iterations)
withUnsafeMutablePointer(to: &audio) { buffer in
    for iteration in 0..<iterations {
        let begin = DispatchTime.now().uptimeNanoseconds
        gain.process(buffer, frameCount: frames)
        output.process(buffer, frames: frames, bits: 32)
        durations[iteration] = DispatchTime.now().uptimeNanoseconds - begin
    }
}
durations.sort()
let result: [String: Any] = ["iterations":iterations, "frames":frames,
 "p50_microseconds":Double(durations[iterations / 2]) / 1000,
 "p95_microseconds":Double(durations[iterations * 95 / 100]) / 1000,
 "p99_microseconds":Double(durations[iterations * 99 / 100]) / 1000,
 "max_microseconds":Double(durations.last!) / 1000,
 "scope":"Synthetic stereo gain, meter, and output gain only; excludes capture, conversion, HAL, scheduling, and acoustic latency"]
print(String(data: try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]), encoding: .utf8)!)
SWIFT
xcrun swiftc -O -swift-version 6 "$repo_root/FreeFlow/AudioEngine/Processing/RealtimeGainProcessor.swift" "$benchmark_dir/main.swift" -o "$benchmark_dir/benchmark"
"$benchmark_dir/benchmark"
