import Testing
@testable import Submix

@Suite("AudioOutputDevice.symbolName(forName:transport:)")
struct AudioDeviceSymbolTests {

    @Test("Device name maps to the expected SF Symbol", arguments: [
        ("AirPods Pro", "airpodspro"),
        ("✨jessoo✨'s AirPods Max - Find My", "airpodsmax"),
        ("AirPods", "airpods.gen3"),
        ("HomePod mini", "homepodmini"),
        ("Living Room HomePod", "homepod"),
        ("Apple TV 4K", "appletv"),
        ("Beats Studio Pro", "beats.headphones"),
        ("MacBook Pro Speakers", "laptopcomputer"),
        ("Studio Display Speakers", "display"),
    ])
    func mapsKnownNames(name: String, expected: String) {
        #expect(AudioOutputDevice.symbolName(forName: name, transport: .other) == expected)
    }

    @Test("More specific AirPods names win over the generic prefix")
    func airPodsCascadeOrdering() {
        #expect(AudioOutputDevice.symbolName(forName: "AirPods Pro", transport: .bluetooth) == "airpodspro")
        #expect(AudioOutputDevice.symbolName(forName: "AirPods Max", transport: .bluetooth) == "airpodsmax")
        #expect(AudioOutputDevice.symbolName(forName: "AirPods", transport: .bluetooth) == "airpods.gen3")
    }

    @Test("Unrecognized Bluetooth devices fall back to headphones, not AirPods Pro")
    func bluetoothFallbackIsHeadphones() {
        #expect(AudioOutputDevice.symbolName(forName: "EPOS ADAPT 260", transport: .bluetooth) == "headphones")
        #expect(AudioOutputDevice.symbolName(forName: "WONDERBOOM", transport: .bluetooth) == "headphones")
    }
}
